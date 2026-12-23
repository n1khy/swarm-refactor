# SwarmRefactor

Asynchronous multi-agent Python refactoring loop built on a lightweight `asyncio` actor model, an isolated `pytest` subprocess sandbox, and traceback-guided iteration.

## Features

- **Actor Model (`swarm_refactor.actors`)**: `Actor`, `ActorRef`, `ActorState`, `ActorSystem`, frozen Pydantic `Envelope`, priority-ordered `PriorityMailbox`, and `CircuitBreaker` with dead-letter routing for undeliverable or circuit-open messages.
- **Role-Based Agents (`swarm_refactor.agents`)**:
  - `ManagerActor`: coordinates task dispatch, tracks diagnoses, and retries up to `max_attempts`.
  - `WorkerActor`: prompts an `LLMClient` with source code, tests, and prior `CriticDiagnosis` feedback, emitting a `PatchProposal` with unified diff.
  - `CriticActor`: runs candidate code against tests in `SandboxExecutor` and returns a `CriticDiagnosis`.
- **Sandboxed Verification (`swarm_refactor.sandbox`)**:
  - `SandboxExecutor`: runs `ASTSecurityGate` static checks before spawning `python -m pytest` inside a temporary directory with a sanitized environment, timeout enforcement, and POSIX `rlimit` bounds (512 MB address space, 5s CPU, 10 MB file size, no core dumps).
  - `TracebackAnalyzer`: parses exception type, message, culprit line/function, and builds corrective guidance from test output.
- **Context Utilities (`swarm_refactor.memory`)**:
  - `ContextCompressor.extract_ast_skeleton(code)` and `ContextCompressor.compute_diff(original, modified, filename)`.
  - `EpisodicMemory` for storing and retrieving prior error-to-diff episodes.
- **LLM Backends (`swarm_refactor.llm.LLMClient`)**: supports `mock` (offline deterministic reflection for tests/demo), `ollama` (`http://localhost:11434/api/generate`), and `vllm` (`http://localhost:8000/v1/chat/completions`).

## Requirements

- Python `>=3.10`
- Runtime dependencies: `httpx>=0.27.0`, `pydantic>=2.7.0`
- Dev dependencies: `pytest>=8.0.0`, `pytest-asyncio>=0.23.0`

## Installation

```bash
git clone https://github.com/n1khy/swarm-refactor.git
cd swarm-refactor
uv pip install -e ".[dev]"
```

## CLI Usage

```bash
# Run the built-in offline demo (mock provider)
swarm-refactor --demo
# or: python -m swarm_refactor.cli --demo

# Refactor a file against a test file using Ollama
swarm-refactor \
  --provider ollama \
  --model deepseek-coder:6.7b \
  --file path/to/module.py \
  --tests path/to/test_module.py \
  --objective "Fix edge cases and preserve signatures"

# Use an OpenAI-compatible vLLM endpoint
swarm-refactor \
  --provider vllm \
  --model Qwen/Qwen2.5-Coder-7B-Instruct \
  --file path/to/module.py \
  --tests path/to/test_module.py
```

Flags: `--demo`, `--file`/`-f`, `--tests`/`-t`, `--objective`/`-o`, `--provider`/`-p` (`mock` | `ollama` | `vllm`), `--model`/`-m`, `--verbose`/`-v`.

## Python API

```python
import asyncio
from swarm_refactor.orchestrator import SwarmOrchestrator

SOURCE = """
def divide(a, b):
    return a / b
"""

TESTS = """
from candidate import divide

def test_valid():
    assert divide(10, 2) == 5

def test_zero():
    assert divide(10, 0) == 0.0
"""

async def main():
    orchestrator = SwarmOrchestrator(
        provider="mock",  # or "ollama", "vllm"
        endpoint=None,    # optional override URL
        model="deepseek-coder:6.7b",
        sandbox_timeout=6.0,
    )
    result = await orchestrator.refactor_code(
        source_code=SOURCE,
        test_code=TESTS,
        objective="Handle zero divisor safely",
        file_path="module.py",
        max_attempts=5,
    )
    print(result.success, result.iterations)
    print(result.final_code)

asyncio.run(main())
```

### Schemas (`swarm_refactor.schemas`)

- `RefactorTask`: `task_id`, `file_path`, `source_code`, `test_code`, `objective`, `attempt=1`, `max_attempts=5`, `prior_diagnosis=None`
- `PatchProposal`: `task_id`, `worker_id`, `refactored_code`, `explanation`, `diff`, `attempt`
- `CriticDiagnosis`: `task_id`, `passed`, `exit_code`, `stdout`, `stderr`, `error_summary`, `culprit_line=None`, `culprit_function=None`, `constitutional_guidance`
- `TaskFinished`: `task_id`, `success`, `final_code`, `iterations`, `diagnoses=[]`

## Tests

```bash
uv run --extra dev pytest tests/ -v
```

`tests/test_swarm.py` covers actor lifecycle and messaging, dead-letter routing, priority mailbox ordering, circuit breaker state transitions and fault containment, AST skeletonization and unified diff computation, episodic memory, traceback parsing, sandbox security gate rejection, sandbox pass/fail execution, and end-to-end orchestrator convergence.

## License

Apache License 2.0 — see [LICENSE](LICENSE) and [NOTICE](NOTICE).
