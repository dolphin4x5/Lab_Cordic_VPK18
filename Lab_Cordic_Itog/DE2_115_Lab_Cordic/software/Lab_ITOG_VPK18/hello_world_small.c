/*
Nios II test for the CORDIC Avalon-MM component on the DE2-115.
Inspect cordic_ip_version, cordic_results_q14 and cordic_test
in the debugger. Stop at cordic_test.finished after the test.

The BDF connects KEY[1] through an inverter to the SW PIO.
After PASS, LEDG6 is on. LEDG[4:0] shows the selected result
rounded to units of 1/32: sin(30 degrees) with KEY[1] released,
cos(30 degrees) while KEY[1] is pressed.
During the test LEDG0 is on. On failure LEDG5 is on and LEDG[4:0]
shows the stage code. LEDG7 is driven by the board's hardware counter.
*/
#include "system.h"
#include "alt_types.h"
#include "io.h"
#include "altera_avalon_pio_regs.h"
/* IORD and IOWR use word offsets, matching the CORDIC address port. */
enum {
REG_VERSION = 0x00,
REG_CONTROL = 0x04,
REG_STATUS = 0x08,
REG_INPUT = 0x12,
REG_MEMORY = 0x16,
REG_OUTPUT = 0x20,
REG_ITERATIONS = 0x24,
REG_ERRORS = 0x28
};
enum {
CMD_START = 1u,
CMD_RESET = 2u,
MEM_READ = 1u,
MEM_WRITE = 2u,
STATUS_DONE = 1u,
STATUS_BUSY = 2u,
STATUS_READY = 4u,
ERROR_COMMAND = 1u,
ERROR_STATE = 2u,
ERROR_ITERATIONS = 4u,
ERROR_INPUT_FULL = 8u
};
enum test_stage {
TEST_RUNNING = 0,
TEST_VERSION = 1,
TEST_RESET = 2,
TEST_COMMANDS = 3,
TEST_ITERATIONS = 4,
TEST_INPUT = 5,
TEST_OVERFLOW = 6,
TEST_START_OR_TIMEOUT = 7,
TEST_FIFO_DATA = 8,
TEST_FIFO_EMPTY = 9,
TEST_PASSED = 0x40
};
#define EXPECTED_IP_VERSION 0x00010000u
#define POLL_LIMIT 100000u
#define TOLERANCE_Q14 32
struct test_vector {
alt_u32 input;
alt_16 expected_q14;
};
/* Same input words and order as code/memfile.dat. Bit 16 selects cosine. */
static const struct test_vector vectors[] = {
{0x00555u, 4239}, {0x00aabu, 8193}, {0x01000u, 11585},
{0x01555u, 14188}, {0x01aabu, 15826}, {0x02000u, 16384},
{0x02555u, 15826}, {0x02aabu, 14188}, {0x03000u, 11585},
{0x03555u, 8193}, {0x03aabu, 4239}, {0x04000u, 0},
{0x10555u, 15826}, {0x10aabu, 14188}, {0x11000u, 11585},
{0x11555u, 8193}, {0x11aabu, 4239}, {0x12000u, 0},
{0x12555u, -4239}, {0x12aabu, -8193}, {0x13000u, -11585},
{0x13555u, -14188}, {0x13aabu, -15826}, {0x14000u, -16384}
};
#define VECTOR_COUNT (sizeof(vectors) / sizeof(vectors[0]))
#define SIN_30_INDEX 1u
#define COS_30_INDEX 13u
#define LED_PASS 0x40u
#define LED_FAIL 0x20u
volatile alt_16 cordic_results_q14[VECTOR_COUNT];
volatile alt_u32 cordic_ip_version;
enum io_operation {
IO_IDLE = 0,
IO_READING = 1,
IO_WRITING = 2
};
volatile struct {
enum test_stage stage;
alt_u32 batch_size;
alt_u32 vector_index;
alt_u32 expected;
alt_u32 actual;
alt_u32 reg_word_offset;
alt_u32 max_error_q14;
enum io_operation io_pending;
alt_u32 write_value;
alt_u32 results_written;
alt_u32 finished;
} cordic_test;
static alt_u32 cordic_read(unsigned int reg)
{
alt_u32 value;
cordic_test.reg_word_offset = reg;
cordic_test.io_pending = IO_READING;
value = IORD(CORDIC_LAB3_TOP_0_BASE, reg);
cordic_test.actual = value;
cordic_test.io_pending = IO_IDLE;
return value;
}
static void cordic_write(unsigned int reg, alt_u32 value)
{
cordic_test.reg_word_offset = reg;
cordic_test.write_value = value;
cordic_test.io_pending = IO_WRITING;
IOWR(CORDIC_LAB3_TOP_0_BASE, reg, value);
cordic_test.io_pending = IO_IDLE;
}
static int expect_register(unsigned int reg, alt_u32 expected)
{
cordic_test.expected = expected;
return cordic_read(reg) == expected;
}
static enum test_stage check_registers(void)
{
cordic_test.stage = TEST_VERSION;
cordic_test.expected = EXPECTED_IP_VERSION;
cordic_ip_version = cordic_read(REG_VERSION);
if (cordic_ip_version != EXPECTED_IP_VERSION)
return TEST_VERSION;
cordic_test.stage = TEST_RESET;
cordic_write(REG_CONTROL, CMD_RESET);
if (!expect_register(REG_STATUS, STATUS_READY) ||
!expect_register(REG_OUTPUT, 0u) ||
!expect_register(REG_ERRORS, 0u) ||
!expect_register(REG_ITERATIONS, 16u))
return TEST_RESET;
cordic_test.stage = TEST_COMMANDS;
cordic_write(REG_CONTROL, CMD_START | CMD_RESET);
if (!expect_register(REG_ERRORS, ERROR_COMMAND) ||
!expect_register(REG_STATUS, STATUS_READY))
return TEST_COMMANDS;
cordic_write(REG_ERRORS, ERROR_COMMAND);
if (!expect_register(REG_ERRORS, 0u))
return TEST_COMMANDS;
cordic_write(REG_MEMORY, MEM_READ | MEM_WRITE);
if (!expect_register(REG_ERRORS, ERROR_COMMAND))
return TEST_COMMANDS;
cordic_write(REG_ERRORS, ERROR_COMMAND);
cordic_test.stage = TEST_ITERATIONS;
cordic_write(REG_ITERATIONS, 3u);
cordic_write(REG_CONTROL, CMD_START);
if (!expect_register(REG_ERRORS, ERROR_ITERATIONS) ||
!expect_register(REG_STATUS, STATUS_READY))
return TEST_ITERATIONS;
cordic_write(REG_ERRORS, ERROR_ITERATIONS);
cordic_write(REG_ITERATIONS, 16u);
if (!expect_register(REG_ERRORS, 0u) ||
!expect_register(REG_ITERATIONS, 16u))
return TEST_ITERATIONS;
return TEST_PASSED;
}
static int wait_for_done(void)
{
unsigned int poll;
cordic_test.expected = STATUS_DONE;
/* With a short batch, the first status read can already see DONE. */
for (poll = 0; poll < POLL_LIMIT; ++poll) {
alt_u32 status = cordic_read(REG_STATUS);
if (status == STATUS_DONE)
return 1;
if (status != STATUS_BUSY) {
cordic_test.expected = STATUS_DONE;
cordic_test.actual = status;
return 0;
}
}
cordic_test.expected = STATUS_DONE;
cordic_test.actual = STATUS_BUSY;
return 0;
}
static enum test_stage check_batch(unsigned int count)
{
unsigned int i;
cordic_test.stage = TEST_INPUT;
cordic_test.batch_size = count;
cordic_test.results_written = 0u;
for (i = 0; i < count; ++i) {
cordic_test.vector_index = i;
cordic_write(REG_INPUT, vectors[i].input);
if (!expect_register(REG_INPUT, vectors[i].input))
return TEST_INPUT;
cordic_write(REG_MEMORY, MEM_WRITE);
if (!expect_register(REG_ERRORS, 0u))
return TEST_INPUT;
}
if (count == VECTOR_COUNT) {
/* A 25th word must be rejected without overwriting the first one. */
cordic_test.stage = TEST_OVERFLOW;
cordic_test.vector_index = count;
cordic_write(REG_INPUT, 0x1c000u);
cordic_write(REG_MEMORY, MEM_WRITE);
if (!expect_register(REG_ERRORS, ERROR_INPUT_FULL))
return TEST_OVERFLOW;
cordic_write(REG_ERRORS, ERROR_INPUT_FULL);
if (!expect_register(REG_ERRORS, 0u))
return TEST_OVERFLOW;
}
cordic_test.vector_index = 0u;
cordic_test.stage = TEST_START_OR_TIMEOUT;
cordic_write(REG_CONTROL, CMD_START);
if (!wait_for_done())
return TEST_START_OR_TIMEOUT;
cordic_test.stage = TEST_FIFO_DATA;
for (i = 0; i < count; ++i) {
alt_u32 raw;
alt_32 result;
alt_32 error;
cordic_test.vector_index = i;
cordic_write(REG_MEMORY, MEM_READ);
raw = cordic_read(REG_OUTPUT) & 0xffffu;
result = (alt_32)raw;
if (raw & 0x8000u)
result -= 0x10000;
cordic_results_q14[i] = (alt_16)result;
cordic_test.results_written = i + 1u;
error = result - vectors[i].expected_q14;
if (error < 0)
error = -error;
if ((alt_u32)error > cordic_test.max_error_q14)
cordic_test.max_error_q14 = (alt_u32)error;
if (error > TOLERANCE_Q14) {
cordic_test.reg_word_offset = REG_OUTPUT;
cordic_test.expected = (alt_u16)vectors[i].expected_q14;
cordic_test.actual = raw;
return TEST_FIFO_DATA;
}
if (!expect_register(REG_OUTPUT, raw) ||
!expect_register(REG_ERRORS, 0u))
return TEST_FIFO_DATA;
}
cordic_test.stage = TEST_FIFO_EMPTY;
if (!expect_register(REG_STATUS, STATUS_READY))
return TEST_FIFO_EMPTY;
cordic_write(REG_MEMORY, MEM_READ);
if (!expect_register(REG_ERRORS, ERROR_STATE))
return TEST_FIFO_EMPTY;
cordic_write(REG_ERRORS, ERROR_STATE);
if (!expect_register(REG_ERRORS, 0u))
return TEST_FIFO_EMPTY;
return TEST_PASSED;
}
int main(void)
{
	enum test_stage stage;
	cordic_test.stage = TEST_RUNNING;
	cordic_test.finished = 0u;
	IOWR_ALTERA_AVALON_PIO_DATA(LED_BASE, 0x01u);
	stage = check_registers();
	if (stage == TEST_PASSED)
	stage = check_batch(2u);
	if (stage == TEST_PASSED)
	stage = check_batch(VECTOR_COUNT);
	cordic_test.stage = stage;
	cordic_test.finished = 1u;
	for (;;) {
		alt_u32 leds = LED_FAIL | (alt_u32)stage;
		if (stage == TEST_PASSED) {
				unsigned int index = IORD_ALTERA_AVALON_PIO_DATA(SW_BASE) != 0u ? COS_30_INDEX : SIN_30_INDEX;
				alt_u32 result = (alt_u16)cordic_results_q14[index];
/* Convert these two positive Q2.14 values to units of 1/32. */
				leds = LED_PASS | ((result + 256u) >> 9);
}
IOWR_ALTERA_AVALON_PIO_DATA(LED_BASE, leds);
}
}
