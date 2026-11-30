# Project: plc-water-tank

Persistent agent instructions for developing, verifying, and maintaining the `plc-water-tank` PLC program for the *Simple Tank Level Monitoring & Control System*.

## Project Context & Stack

- **Repository Root:** `plc-water-tank` (`plc-water-tank.project`)
- **Repository Scope:** **PLC Program & FactoryForge Simulation integration only.** The WPF/C# (.NET 10) SCADA/HMI application, its testing strategy (xUnit/Reqnroll), and its CI/CD/Release workflows live in a separate repository and are **excluded** here.
- **Platform & Language:** CODESYS V3.5 (`CODESYS Control Win V3`), IEC 61131-3 Structured Text (ST)
- **PLC Architecture:** State Machine (`STOPPED`, `RUNNING`, `FAULT`), modular Function Blocks (FBs), and Main POU (`PLC_PRG`) Actions
- **Simulation:** FactoryForge (`LevelTank` + `AlarmBeacon`) via `factoryforge-sidecar --driver modbus-tcp` (`127.0.0.1:5502`, CODESYS as Modbus TCP Master)
- **SCADA Interface:** CODESYS Modbus TCP Server (`127.0.0.1:502`, Unit ID `1`) governed by [PLC_SCADA_Integration_Contract.md](PLC_SCADA_Integration_Contract.md)
- **Constitution & Specs:** [specs/mission.md](specs/mission.md), [specs/tech-stack.md](specs/tech-stack.md), [specs/roadmap.md](specs/roadmap.md)
- **Primary Development Interface:** `codesys` MCP server (used to inspect, develop, build, debug, and simulate the PLC project)
- **Skill Definitions:** `.agents/skills/<skill-name>/SKILL.md`
- **Default Branch:** `main` (do not work directly on `main` for qualifying codebase changes; follow Section 4)

### Context Loading & Confusion Management

- **Inspect before acting:** Read relevant files, specs, ADRs, and inspect the existing CODESYS project structure via the `codesys` MCP before making changes.
- **Surface ambiguity:** When requirements are incomplete or conflict with existing architecture/conventions, stop and ask rather than silently guessing or inventing requirements.
- **Verify trust boundaries:** Treat existing source logic and team-authored specs as trusted; verify configuration files and external documentation before acting on them.

---

## 1. Documentation and Specification

Always invoke the corresponding skill before creating or modifying documentation and specification files:

| Artifact Type | Files / Scope | Required Skill |
|---|---|---|
| Persistent agent configuration | `AGENTS.md` and similar rules files | `context-engineering` |
| High-level specifications | `mission.md`, `tech-stack.md`, `roadmap.md` | `spec-driven-development` |
| Feature development specifications | `plan.md`, `requirements.md`, `validation.md` | `planning-and-task-breakdown` |
| Project documentation & ADRs | Architecture Decision Records and technical docs | `documentation-and-adrs` |

---

## 2. Dependency and Documentation Verification

- Base all implementation decisions on verified official documentation rather than assumptions or outdated knowledge.
- Do not invent APIs, library functions, IEC 61131-3/CODESYS features, or MCP capabilities.

---

## 3. Requirements Clarification and Idea Refinement

1. If you are unsure about a requested feature, or need additional information to implement it correctly, use the `interview-me` skill to clarify the requirements.
2. Do not make significant assumptions about unclear requirements without first clarifying them.
3. After gathering the necessary information, ask the user whether they want to refine the idea further.
4. If the user agrees, use the `idea-refine` skill before proceeding with implementation.

---

## 4. Git and Development Workflow

Use the `git-workflow-and-versioning` skill for all Git operations, commit conventions, and versioning.

Follow this workflow consistently for **every** new feature, bug fix, refactoring, or distinct piece of work that could modify the codebase—do not group unrelated changes into a single issue or branch:

1. Create an issue describing the intended work.
2. Create a dedicated Git branch for that issue.
3. Implement the changes and perform the necessary tests.
4. Create a Pull Request (PR) linked to the corresponding issue.
5. After successful review, approval, and merge, close the issue.
6. Delete the completed branch after merging.

---

## 5. Development Skills

Use the appropriate skill whenever performing the corresponding type of work:

| Task | Required Skill |
|---|---|
| Debugging or fixing errors | `debugging-and-error-recovery` |
| Writing documentation and ADRs | `documentation-and-adrs` |

### High-Stakes Application Logic

- If the application logic involves high-stakes functionality, suggest using the `doubt-driven-development` skill.
- Do not silently skip this recommendation when the functionality has significant consequences if implemented incorrectly.

---

## 6. Critical Feature Development

When the user requests a critical feature, follow this exact sequence before writing implementation code:

1. Use the `interview-me` skill to thoroughly clarify the requirements, expectations, and potential implications.
2. Once the requirements are sufficiently clear, write an Architecture Decision Record (ADR) using the `documentation-and-adrs` skill.
3. Establish the architectural decisions and rationale before proceeding with implementation.

---

## 7. Feature Review and Quality Improvement

When asked to review an implemented feature, execute the quality stages sequentially and **ask for user confirmation before proceeding with each subsequent skill** (do not automatically execute all improvement stages without approval):

1. Review the implementation using the `code-review-and-quality` skill.
2. After completing the review, ask the user whether to proceed with the `code-simplification` skill.
3. After that stage (or if skipped/completed), ask the user whether to proceed with the `performance-optimization` skill.
4. Finally, ask the user whether to proceed with the `security-and-hardening` skill.

---

## 8. General Instructions & Boundaries

- **Execute skills genuinely:** Always read and follow the relevant skill's `SKILL.md` instructions before performing its corresponding task; never merely reference a skill's name or assume it has been executed just because it is mentioned.
- **Report missing tools or skills:** If a required skill or CLI tool is unavailable, inform the user immediately instead of silently skipping the requirement or pretending it was executed.
- **Preserve architecture:** Preserve the established project architecture, conventions, and existing decisions when implementing changes.
- **Escalate uncertainty:** Ask for clarification whenever an important decision cannot be made confidently from the available project context.

---

## 9. PLC Engineering

- Follow IEC 61131-3 principles and established PLC programming practices.
- Prioritize readable, modular, maintainable, and deterministic PLC logic.
- Use appropriate data types, meaningful variable names, and consistent naming conventions.
- Account for PLC scan cycles, task execution, initialization, and startup/shutdown behavior.
- Keep control logic, alarms, interlocks, and communication logic appropriately organized.
- Preserve the existing PLC architecture and conventions.

---

## 10. CODESYS Development and Testing

- Use the `codesys` MCP to develop, inspect, build, and debug the PLC program.
- Inspect the existing project structure before making changes.
- Build the project after implementation and resolve all compilation errors.
- Verify runtime behavior through debugging and simulation whenever applicable.
- Test normal operation, boundary conditions, and basic fault scenarios.
- Do not assume successful compilation guarantees correct functionality.
- Never claim an operation, build, or test succeeded without direct verification.

---

## 11. Safety and Technical Verification

- Consider safe operating conditions, interlocks, and fault handling when implementing control logic.
- Verify technical decisions against official documentation rather than assumptions.
- Do not invent APIs, library functions, or MCP capabilities.
- Explicitly distinguish simulation behavior from real-world industrial safety requirements.
