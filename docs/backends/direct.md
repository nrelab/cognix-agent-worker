# Direct backend

See [service configuration](../configuration.md) for authentication and precedence.
The [complete Direct example](../examples/direct.yaml) includes workspace, CLI,
hooks, and environment settings.

| Key under `backend.direct` | Default | Example / purpose |
| --- | --- | --- |
| `workspace_root` | `/var/lib/cognix/workspaces` | `/srv/cognix/workspaces`; parent directory for per-task workspaces. Must be writable. |
| `target_dir` | Unset | `/srv/cognix/project`; use one existing directory for all tasks instead of per-task workspaces. See below. |
| `cognix_path` | `oz` from `PATH` | `/usr/local/bin/cognix`; host CLI binary. |
| `setup_command` | Unset | `/opt/cognix/setup.sh`; host shell command before the agent runs. |
| `teardown_command` | Unset | `/opt/cognix/teardown.sh`; host shell command during workspace cleanup. |
| `environment` | `[]` | `[{name: BUILD_MODE, value: debug}, {name: MY_SECRET}]`; omit `value` to inherit from the worker host. |

Direct execution is not a container sandbox: tasks run with the worker host's
user permissions. The agent receives `HOME`, `TMPDIR`, and `PATH` from the host,
plus task/configuration/setup-file variables; hooks inherit the full worker
environment.

## Shared target directory

Use a separate configuration for an existing checkout:

```yaml
worker_id: my-worker
max_concurrent_tasks: 1
backend:
  direct:
    target_dir: /srv/cognix/project
    cognix_path: /usr/local/bin/cognix
```

Equivalent CLI: `cognix-agent-worker --backend direct --worker-id my-worker
--target-dir /srv/cognix/project --max-concurrent-tasks 1`.
`--target-dir` overrides YAML. This mode disables per-task workspace isolation
and standby support. The directory is not removed after a task; teardown still
runs. Avoid concurrent tasks writing to the same checkout.

Normally cleanup runs teardown and removes the workspace. `cleanup: false`
skips per-task teardown/removal outside target-directory mode, but the backend
still removes lingering directories under its configured workspace root on
worker shutdown. Use a dedicated workspace root, not a directory with unrelated
data, and do not rely on this setting as durable storage.

## Execution and hooks

The direct backend executes tasks directly on the host instead of inside Docker or Kubernetes. It requires the `oz` CLI to be available on `PATH` (or configured explicitly with `backend.direct.cognix_path`) and stores per-task workspaces under `backend.direct.workspace_root` (default: `/var/lib/cognix/workspaces`).

Example config:

```yaml
worker_id: "my-worker"
backend:
  direct:
    workspace_root: "/var/lib/cognix/workspaces"
    cognix_path: "/usr/local/bin/cognix"
```

The Direct backend also supports one-shot workers that accept one task and exit
after that task succeeds, fails, or is cancelled:

```bash
cognix-agent-worker --worker-id "my-worker" --backend direct --one-shot
```

The equivalent config-file setting is top-level:

```yaml
worker_id: "my-worker"
one_shot: true
backend:
  direct:
    workspace_root: "/var/lib/cognix/workspaces"
```

One-shot mode forces `max_concurrent_tasks` to `1` and permanently stops the
worker from claiming another task after its first accepted assignment. The
worker flushes queued task status messages through the WebSocket writer before
closing its connection and exiting. If no task is assigned, it remains
connected until it receives a shutdown signal. Docker, Kubernetes, and Command
backends reject one-shot mode during worker startup.

The `setup_command` and `teardown_command` hooks run via `/bin/sh -c` on Unix and
`cmd /C` on Windows (using `%ComSpec%`, falling back to `cmd.exe`). Hooks inherit
the full worker environment, overlaid with these variables, each under both
its `COGNIX_` and its `COGNIX_` name carrying the same value (`COGNIX_RUN_ID` and `COGNIX_RUN_ID`, and so on):

- `COGNIX_RUN_ID` — the run being executed.
- `COGNIX_WORKER_BACKEND` — always `direct` here.
- `COGNIX_WORKSPACE_ROOT` — the per-task workspace directory, which is also the hook's working directory.
- `COGNIX_ENVIRONMENT_FILE` — setup only. Write `KEY=VALUE` lines here to add variables to the agent's environment.

The teardown hook additionally gets `GIT_CONFIG_GLOBAL`, pointing at the task's isolated git config.
These names are worker-owned: the worker writes them last, so an entry with one of these names in
the backend's `environment` is overwritten rather than honoured.

For example, a Unix setup hook can add a non-secret agent variable:

```yaml
worker_id: my-worker
backend:
  direct:
    setup_command: |
      printf '%s\n' 'BUILD_MODE=debug' >> "$COGNIX_ENVIRONMENT_FILE"
```

Use platform-appropriate shell syntax for hooks on Windows. Generated credentials
belong in the environment file, not in hook output.
