// Regression tests for VM bounds checks: out-of-range bytecode indexes
// and oversized GetVariables requests. The declared VM memories are
// smaller than the allocated ones; memory past the declared size holds
// a sentinel so any out-of-bounds access is detected.
#include "common/consts.h"
#include "vm/vm.h"
#include "transport/buffer/vm-buffer.h"
#include <iostream>
#include <string>
#include <vector>

// hooks required by asebavm and asebavmbuffer
static unsigned sentLen(0);
static bool assertHit(false);
extern "C" void AsebaSendBuffer(AsebaVMState*, const uint8_t*, uint16_t length) { sentLen = length; }
extern "C" uint16_t AsebaGetBuffer(AsebaVMState*, uint8_t*, uint16_t, uint16_t*) { return 0; }
extern "C" const AsebaVMDescription* AsebaGetVMDescription(AsebaVMState*) { return nullptr; }
extern "C" const AsebaLocalEventDescription* AsebaGetLocalEventsDescriptions(AsebaVMState*) { return nullptr; }
extern "C" const AsebaNativeFunctionDescription* const* AsebaGetNativeFunctionsDescriptions(AsebaVMState*) { return nullptr; }
extern "C" void AsebaAssert(AsebaVMState*, AsebaAssertReason) { assertHit = true; }
extern "C" void AsebaNativeFunction(AsebaVMState*, uint16_t) {}
extern "C" void AsebaWriteBytecode(AsebaVMState*) {}
extern "C" void AsebaResetIntoBootloader(AsebaVMState*) {}
extern "C" void AsebaPutVmToSleep(AsebaVMState*) {}

static const uint16_t VAR_DECL(300), VAR_ALLOC(512), BC_DECL(64), BC_ALLOC(256), STACK_N(32);
static const int16_t SENTINEL((int16_t)0xA5A5);

struct Fixture
{
	AsebaVMState vm;
	std::vector<uint16_t> bytecode;
	std::vector<int16_t> variables;
	std::vector<int16_t> stack;
	Fixture() :
		bytecode(BC_ALLOC, 0), // past BC_DECL: 0 == STOP, so a runaway pc halts
		variables(VAR_ALLOC, 0),
		stack(STACK_N, 0)
	{
		vm.nodeId = 1;
		vm.bytecode = &bytecode[0];
		vm.bytecodeSize = BC_DECL;
		vm.variables = &variables[0];
		vm.variablesSize = VAR_DECL;
		vm.stack = &stack[0];
		vm.stackSize = STACK_N;
		AsebaVMInit(&vm);
		vm.pc = 0;
		vm.sp = -1;
		for (uint16_t i = VAR_DECL; i < VAR_ALLOC; ++i)
			variables[i] = SENTINEL;
		vm.flags = ASEBA_VM_EVENT_ACTIVE_MASK;
	}
};

// STORE_INDIRECT / LOAD_INDIRECT with arrayIndex 490 >= variablesSize must be
// rejected (arraySize 1 lets variableIndex 0 pass the arraySize check)
static bool testIndirect(bool store)
{
	Fixture f;
	f.bytecode[0] = ((store ? ASEBA_BYTECODE_STORE_INDIRECT : ASEBA_BYTECODE_LOAD_INDIRECT) << 12) | 490;
	f.bytecode[1] = 1;
	if (store)
		f.stack[0] = 0x1234; // value
	f.vm.sp = 1;
	AsebaVMStep(&f.vm);
	return store ? (f.variables[490] == SENTINEL) : (f.stack[1] != SENTINEL);
}

// EMIT(start, length) must be rejected when the arguments reach past the
// variables memory, or when the word count overflows the send buffer
static bool testEmit(uint16_t start, uint16_t length)
{
	Fixture f;
	f.bytecode[0] = (ASEBA_BYTECODE_EMIT << 12) | 5;
	f.bytecode[1] = start;
	f.bytecode[2] = length;
	AsebaVMStep(&f.vm);
	return sentLen == 0;
}

// SUB_CALL to a destination past the bytecode memory must be rejected and
// must not set pc out of bounds
static bool testSubCallOutOfBounds()
{
	Fixture f;
	f.bytecode[0] = (ASEBA_BYTECODE_SUB_CALL << 12) | 200;
	AsebaVMRun(&f.vm, 10);
	return (f.vm.pc < BC_DECL) && assertHit;
}

// the event vector scan must be clamped to the bytecode memory
static bool testEventAddressOutOfBounds()
{
	Fixture f;
	f.bytecode[0] = 200; // event vector size, far past bytecodeSize
	for (uint16_t i = BC_DECL + 1; i + 1 < BC_ALLOC; i += 2)
	{
		f.bytecode[i] = 42; // event id, only present out of bounds
		f.bytecode[i + 1] = 0x7EEE;
	}
	return AsebaVMGetEventAddress(&f.vm, 42) == 0;
}

// a GetVariables answer for the whole variables memory must fit the fixed
// send buffer
static bool testSendVariablesFitsBuffer()
{
	Fixture f;
	AsebaSendVariables(&f.vm, 0, VAR_DECL);
	return sentLen <= ASEBA_MAX_INNER_PACKET_SIZE;
}

struct Test
{
	const char* name;
	bool (*fn)();
};
static const Test tests[] = {
	{"store-indirect", []() { return testIndirect(true); }},
	{"load-indirect", []() { return testIndirect(false); }},
	{"emit-oob", []() { return testEmit(290, 20); }},
	{"emit-length", []() { return testEmit(0, 290); }},
	{"sub-call", testSubCallOutOfBounds},
	{"event-address", testEventAddressOutOfBounds},
	{"send-variables", testSendVariablesFitsBuffer},
};

int main(int argc, char* argv[])
{
	if (argc != 2)
	{
		std::cerr << "Usage: " << argv[0] << " <test name>" << std::endl;
		return 2;
	}
	sentLen = 0;
	assertHit = false;
	for (unsigned i = 0; i < sizeof(tests)/sizeof(tests[0]); ++i)
		if (std::string(argv[1]) == tests[i].name)
		{
			const bool ok(tests[i].fn());
			std::cout << (ok ? "[ OK ] " : "[ FAILED ] ") << tests[i].name << std::endl;
			return ok ? 0 : 1;
		}
	std::cerr << "Unknown test " << argv[1] << std::endl;
	return 2;
}
