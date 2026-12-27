[English](api.md) | [Português (Brasil)](api.pt-BR.md)

# API reference

## Pipeline values

| Value | Following steps | Output |
| --- | --- | --- |
| `socket` | run | uses the socket |
| `{:skip, socket}` | skipped | uses the socket |
| `{:error, socket, error}` | skipped | calls `fallback(socket, error)` |

## Macro

### `use Skeleton.Phoenix.LiveView, live_view: MyModule`

Injects the functions below (public) into the module. `:live_view` is the module
that implements the behaviour; without the option, compilation fails with
`Live view required`. Requires `assign/3` to be imported beforehand.

## Behaviour callbacks

- `is_authenticated(socket)`: any truthy value means authenticated.
- `fallback(socket, error)`: handles the error and returns a socket. Don't return
  `{:ok, _}` or `{:noreply, _}`: the output function already does the wrapping.

## Injected functions

| Function | Receives `socket` | Receives `:skip` | Receives `:error` |
| --- | --- | --- | --- |
| `ensure_authenticated(p)` | socket, or `:unauthorized` error without a user | **not supported** (crashes) | passes it on |
| `ensure_not_authenticated(p)` | `:unauthorized` error if there is a user | **not supported** (crashes) | passes it on |
| `step(p, fun)` | `fun.(socket)` | passes it on | passes it on |
| `step(p, :connected, fun)` | `fun` only when connected | passes it on | passes it on |
| `step(p, :disconnected, fun)` | `fun` only when disconnected | passes it on | passes it on |
| `ok(p)` | `{:ok, socket}` | `{:ok, socket}` | `{:ok, fallback(...)}` |
| `noreply(p)` | `{:noreply, socket}` | `{:noreply, socket}` | `{:noreply, fallback(...)}` |
| `resolve(p)` | socket | socket | `fallback(...)` |
| `resolve(p, fun)` | `fun.(socket)` if connected, else socket | socket | `fallback(...)` |

### `assign_value(value, socket, key)`

`assign(socket, key, value)` with the value first. Accepts **only** a
`%Phoenix.LiveView.Socket{}`; with `{:skip, _}` or `{:error, _, _}` it raises
`FunctionClauseError`. Use it inside a step:

```elixir
defp load_users(socket) do
  Accounts.list_users()
  |> assign_value(socket, :users)
end
```

### `:connected` and `:disconnected`

`mount` runs twice: on the HTTP render (disconnected) and on the WebSocket
(connected). Use `:connected` for subscriptions, timers, and queries that can
wait. The assigns used in `render` must exist in both passes: set initial values
first.

### `resolve/1` and `resolve/2`

They don't return a tuple. In `resolve/2`, the result of `fun` is returned as is:
if the LiveView callback requires `{:noreply, socket}`, `fun` must return that,
and when disconnected or on error the return value is a bare socket. Prefer
`step` + `ok` / `noreply`.

## Public functions of the `Skeleton.Phoenix.LiveView` module

They implement the injected ones; you normally don't call them directly.

- `do_ensure_authenticated(live_view, socket)`
- `do_ensure_not_authenticated(live_view, socket)`
- `unauthorized(socket)`: returns `{:error, socket, :unauthorized}`.
- `step(:connected | :disconnected, socket, fun)` (note the argument order).
- `resolve(socket, fun)`

## Limitations

- `ensure_*` don't accept `{:skip, socket}` (usually a `BadMapError`, when
  `is_authenticated/1` reads `socket.assigns`).
- `{:error, reason}` is not recognized: it is passed on as if it were a socket,
  and `ok/1` returns `{:ok, {:error, reason}}`.
- There is no permission check, user loading, or `on_mount` integration.
- Exceptions inside a step are not caught; `fallback/2` only handles
  `{:error, socket, error}`.
