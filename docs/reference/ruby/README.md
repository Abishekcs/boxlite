# Ruby API Reference

The `boxlite` gem talks to a running `boxlite serve` over REST and streams execution output over
WebSocket. It requires Ruby 3.3 or newer and has one runtime dependency, `websocket-driver`.

```ruby
require "boxlite"

BoxLite::SimpleBox.open(image: "alpine:latest") do |box|
  puts box.exec("echo", "hello").stdout
end
```

For the design and milestone plan, see
[Ruby SDK: REST-first plan](../../contributing/investigations/2026-11-30-ruby-sdk.md).

## Configuration

`BoxLite.configure` accepts keyword options or a block:

```ruby
BoxLite.configure(url: "https://api.example.com", api_key: ENV["BOXLITE_API_KEY"])

BoxLite.configure do |config|
  config.url = "http://localhost:8100"
  config.read_timeout = 30
end
```

| Option | Default | Meaning |
| --- | --- | --- |
| `url` | `BOXLITE_REST_URL` or `http://localhost:8100` | Server base URL; `http` or `https` |
| `api_key` | `BOXLITE_API_KEY` | Bearer credential |
| `path_prefix` | discovered from `GET /v1/me` | Routing slot substituted into `{prefix}` |
| `open_timeout` | `10` | Connection timeout, seconds |
| `read_timeout` | `60` | Read timeout, seconds |
| `write_timeout` | `60` | Write timeout, seconds |
| `max_retries` | `2` | Retries for idempotent `GET`/`HEAD` only |

`Configuration#inspect` redacts the API key. TLS verification is always on.

## BoxLite

| Method | Returns | Description |
| --- | --- | --- |
| `BoxLite.configuration` | `Configuration` | Current configuration |
| `BoxLite.configure(**options)` | `Configuration` | Replace options |
| `BoxLite.configure { \|config\| }` | `Configuration` | Mutate the current configuration |
| `BoxLite.client` | `Client` | Cached client for the current configuration |
| `BoxLite.reset!` | `nil` | Drop cached configuration and client |

## Client

| Method | Description |
| --- | --- |
| `config` | `GET /v1/config`; unauthenticated |
| `me` | `GET /v1/me`; also records `path_prefix` |
| `create_box(**options)` | `POST /v1/boxes`, returns a `Box` |
| `boxes` | `GET /v1/boxes`, returns `Array<Box>` |
| `get_box(id)` | `GET /v1/boxes/{id}` |
| `start_box(id)` | `POST /v1/boxes/{id}/start` |
| `stop_box(id)` | `POST /v1/boxes/{id}/stop` |
| `remove_box(id, force: false)` | `DELETE /v1/boxes/{id}` |
| `path(*segments)` | API path including `/v1` and the routing slot |
| `websocket_url(path, query:)` | Absolute `ws://` or `wss://` URL |

`create_box` passes through the REST `CreateBoxRequest` fields: `name`, `image`, `rootfs_path`,
`checkpoint_id`, `cpus`, `memory_mib`, `disk_size_gb`, `working_dir`, `env`, `entrypoint`, `cmd`,
`user`, `auto_stop`, `auto_delete`, `auto_resume`, `labels`, `advanced`, and `idempotency_key`.
Nil values are omitted. `image` defaults to `alpine:latest` server-side.

## Box

| Method | Description |
| --- | --- |
| `id`, `name`, `status`, `image`, `cpus`, `memory_mib`, `created_at`, `updated_at`, `auto_stop`, `auto_delete` | Metadata accessors |
| `running?` | `status == "running"` |
| `refresh` | Re-read metadata |
| `start`, `stop` | Lifecycle transitions; update metadata |
| `remove(force: false)` | Delete the box; `force` removes a running box |
| `exec(*argv, **options)` | Run a command, return `ExecResult` |
| `exec!(*argv, **options)` | Like `exec`, raise `ExecFailed` on non-zero exit |
| `exec_stream(*argv, **options) { \|chunk\| }` | Yield `Chunk` values; returns `ExecResult` with the exit code |

Exec options:

| Option | Meaning |
| --- | --- |
| `env:` | Hash of environment overrides |
| `working_dir:` | Working directory inside the box |
| `timeout:` | Execution timeout in seconds; on expiry the client kills the execution |
| `tty:` | Allocate a pseudo-terminal |
| `user:` | `name`, `uid`, `name:group`, or `uid:gid` |
| `stdin:` | String written to stdin, then closed |

`exec` and `exec_stream` send:

```json
{"command":"sh","args":["-c","echo hi"],"env":{},"working_dir":"/tmp","timeout_seconds":5}
```

They then attach read-only to `GET /v1/boxes/{box_id}/executions/{exec_id}/attach?stdin=0`
(`stdin=1` when `stdin:` is supplied). Server binary frames are `[channel:u8][payload]`, with
`0x01` for stdout and `0x02` for stderr. Text frames are `{"type":"exit","exit_code":N}` or
`{"type":"error","message":"..."}`. A second attach returns 409 and raises `ConflictError`.

If the socket closes before an exit frame, the client reads
`GET /v1/boxes/{box_id}/executions/{exec_id}` once and uses its `exit_code`, `timed_out`, or
`killed` status. A stream that is still running raises `ConnectionError`.

## SimpleBox

```ruby
BoxLite::SimpleBox.open(image: "alpine:latest") do |box|
  box.exec("echo", "hi")
end
```

| Method | Description |
| --- | --- |
| `.open(**options) { \|box\| }` | Create, yield, and remove with `force: true` in an `ensure` |
| `.open(**options)` | Create and return an open `SimpleBox`; caller must `close` |
| `id`, `status`, `box` | Accessors |
| `exec`, `exec!`, `exec_stream` | Delegates to `Box` |
| `start`, `stop`, `refresh` | Delegates to `Box` |
| `close` | Remove the box; idempotent |

If the block raises and removal also fails, the gem warns and re-raises the block's exception.
If the block succeeds but removal fails, the removal error is raised.

## ExecResult and Chunk

`ExecResult` exposes `stdout`, `stderr`, `exit_code`, and `success?`. A non-zero exit is a
normal result; only `exec!` raises `ExecFailed`.

`Chunk` exposes `stream` (`:stdout` or `:stderr`), `data`, `stdout?`, and `stderr?`.
`exec_stream` does not accumulate output.

## Errors

| Class | Status or cause |
| --- | --- |
| `BoxLite::Error` | Base class; carries `code`, `status`, `request_id`, `body` |
| `BoxLite::ConnectionError` | Unreachable server, DNS failure, reset, dropped stream |
| `BoxLite::AuthenticationError` | 401 or 403 |
| `BoxLite::NotFoundError` | 404 |
| `BoxLite::ConflictError` | 409, including a second attach |
| `BoxLite::TimeoutError` | Open, read, or execution deadline |
| `BoxLite::APIError` | Any other non-2xx response |
| `BoxLite::ExecFailed` | `exec!` on a non-zero exit; `#result` is the `ExecResult` |

Error bodies are accepted in the canonical `{"error":{"code","message","type","request_id"}}`
shape and the legacy flat `{"code","message"}` shape.

## Fibers

The client opens one connection per request, holds no mutex across I/O, and never installs a
scheduler. `Net::HTTP` and the WebSocket read/write loop use `read_nonblock`/`write_nonblock`
with `wait_readable`/`wait_writable`, which reach a host scheduler's `io_wait` hook. Under Rage
or Async, concurrent boxes overlap without threads; without a scheduler, calls block the thread.
