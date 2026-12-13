# ai-multiagent-management

Project to test environments that can be used to work with multiple agents at a time.

Environments can be classified as desktop based or deployable.

Example of deskop based solution is:
* VS Code
* T3 Code (https://t3.codes/)
* Orca (https://orca.dev/)

Examples of deployable solutions are
* OpenHands https://github.com/OpenHands/OpenHands → [`openhands/`](openhands/) — working docker-compose deployment
* UseAgent https://github.com/useagenthq/useagent → [`useagent/`](useagent/) — working docker-compose deployment

Each folder contains a runnable `docker-compose.yml` with the full environment, pinned image versions, an `.env.example`, and its own README.



## Goals

### Workflow Support
* Environment supports specification and implementation of agentic workflows

### Extensibility and configuration
* Open source license  of the environment
* Environment can work with various open source agents such as Goose
* Environment allows custom agents to be added
* Environment can work with any LLM, including local ones
* Environment allows different agent parameters to be configured

### Interoperability
* Environment can work with agents that are distributed and use different communication technologies and protocols
* Environment implements different standards such as MCP and A2A to communicate with agents

### Guardrails and management
* Environment has extensive guardrails and agent control and management mechanisms (something like rules)
* New management and control mechanisms can be added to the environment easily

### Observability and Evaluation
* Environment provides mechanisms for monitoring and logging agent activities
* Environment provides tracing and aggregation of agent monitoring and activities
* Environment provides method for evaluating agent performance and effectiveness