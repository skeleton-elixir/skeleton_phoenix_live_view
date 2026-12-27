[English](testing-and-troubleshooting.md) | [Português (Brasil)](testing-and-troubleshooting.pt-BR.md)

# Testing, common errors, and diagnosis

## Testing

Use `Phoenix.LiveViewTest` with your application's `ConnCase`. The example below
is self-contained; in a Phoenix project, replace the header with
`use AppWeb.ConnCase` and `log_in/1` with your helper. Recent LiveView versions
require `{:lazy_html, ">= 0.1.0", only: :test}` (older ones, `floki`).

```elixir
defmodule AppWeb.UsersLiveTest do
  use ExUnit.Case, async: true

  import Phoenix.ConnTest
  import Phoenix.LiveViewTest

  @endpoint AppWeb.Endpoint

  defp log_in(user_id) do
    build_conn() |> Plug.Test.init_test_session(%{"user_id" => user_id})
  end

  test "visitor is redirected" do
    assert {:error, {:redirect, %{to: "/login"}}} = live(log_in(nil), "/users")
  end

  test "logged-in user doesn't see the login page and doesn't loop" do
    assert {:error, {:redirect, %{to: "/"}}} = live(log_in("admin"), "/login")
    assert {:ok, _view, _html} = live(log_in("admin"), "/")
  end

  test "lists only after connecting; handle_params applies the filter" do
    html = log_in("admin") |> get("/users") |> html_response(200)
    refute html =~ "Ana"

    {:ok, view, html} = live(log_in("admin"), "/users?filter=active")
    assert html =~ "Ana"
    assert has_element?(view, "#filter", "active")
  end

  test "admin deletes" do
    {:ok, view, _} = live(log_in("admin"), "/users")
    view |> element("#user-regular button") |> render_click()
    refute has_element?(view, "#user-regular")
  end

  test "regular user cannot delete" do
    {:ok, view, _} = live(log_in("regular"), "/users")

    assert {:error, {:redirect, %{to: "/"}}} =
             view |> element("#user-admin button") |> render_click()
  end

  test "missing record, even with a forged id" do
    {:ok, view, _} = live(log_in("admin"), "/users")
    assert {:error, {:redirect, %{to: "/users"}}} = render_click(view, "delete", %{"id" => "x"})
  end

  test "validation error shows a flash without redirecting" do
    {:ok, view, _} = live(log_in("admin"), "/users")
    render_submit(view, "rename", %{"name" => ""})
    assert has_element?(view, "#user-admin")
  end

  test "handle_info reloads" do
    {:ok, view, _} = live(log_in("admin"), "/users")
    send(view.pid, :reload)
    assert render(view) =~ "Bia"
  end

  test "fallback in isolation" do
    socket = %Phoenix.LiveView.Socket{assigns: %{__changed__: %{}, flash: %{}}}
    socket = AppWeb.LiveView.fallback(socket, :unauthorized)
    assert {:redirect, %{to: "/login"}} = socket.redirected
  end

  test "LiveComponent: update and handle_event" do
    socket = %Phoenix.LiveView.Socket{assigns: %{__changed__: %{}, flash: %{}}}
    {:ok, socket} = AppWeb.CounterComponent.update(%{current_user: %{}, id: "c"}, socket)
    {:noreply, socket} = AppWeb.CounterComponent.handle_event("inc", %{}, socket)
    assert socket.assigns.count == 1
  end
end
```

What to test on every protected screen: visitor, user without permission, forged
id in the event, and happy path. A redirect shows up as
`{:error, {:redirect, %{to: ...}}}`.

## Common errors

| Symptom | Cause | Fix |
| --- | --- | --- |
| `Live view required` | `use` without `:live_view` | pass `live_view: AppWeb.LiveView` |
| `undefined function assign/3` | the library's `use` comes before `use Phoenix.LiveView`, or is in a plain module | move it after |
| `fallback/2 is undefined or private` | old code with `fallback/1` | implement `fallback(socket, error)` |
| `FunctionClauseError` in `fallback/2` | error without a clause | add the final clause |
| `defp step/2 already defined as def` | a function of yours has the name of an injected one (`step`, `ok`, `noreply`, `resolve`, `assign_value`, `ensure_*`) | rename yours |
| `FunctionClauseError` in `step/3` | atom other than `:connected`/`:disconnected` | fix the atom |
| `BadMapError` in `ensure_*` | it received `{:skip, socket}` | protect before the step that skips |
| `KeyError: key :x not found` after an error in `mount` | `fallback/2` didn't redirect | redirect, or set the assigns first |
| Redirect loop | the target produces the same error | public target; separate login from home |

## Diagnosis

- **Everyone gets redirected:** the user isn't in the assign that
  `is_authenticated/1` reads. Check the route's `on_mount`/`live_session`.
- **A step doesn't run:** an earlier one returned `:skip` or `:error`, or it is
  `:connected` and you are on the HTTP render (or in a test with `%Socket{}`).
- **The page renders despite `:unauthorized`:** `fallback/2` returned the socket
  without redirecting.
- **Invalid callback return:** `ok/1`/`noreply/1` is missing, or a step returned
  `{:noreply, socket}` or `{:error, reason}`.
