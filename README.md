[English](README.md) | [Português (Brasil)](README.pt-BR.md)

# About Skeleton Phoenix Live View

Skeleton Phoenix Live View makes it easier to build LiveViews in your application, letting you keep your methods lean and self-explanatory.

Instead of repeating `case` and `if` in every `mount` and `handle_event`, you chain steps into a pipeline. The first step that fails stops the remaining ones, and the error is handled in a single place:

```elixir
socket
|> ensure_authenticated()
|> step(&load_user(&1, id))
|> step(&authorize_deletion/1)
|> step(&delete/1)
|> noreply()
```

## Installation

```elixir
# mix.exs

def deps do
  [
    {:skeleton_phoenix_live_view, github: "skeleton-elixir/skeleton_phoenix_live_view"}
  ]
end
```

> The version published on Hex (`1.0.1`) predates the API described here: it has no `step`, `ok`, `noreply`, or `fallback/2` on output errors. So install it from GitHub.

Requires Elixir `~> 1.8` and `phoenix_live_view >= 0.17.0`. The `phoenix_live_view` version your application picks may require a newer Elixir.

## Configuration

Create the module that implements the behaviour. It answers two questions: is there an authenticated user (`is_authenticated/1`), and what to do when the pipeline fails (`fallback/2`).

```elixir
# lib/app_web/live_view.ex

defmodule AppWeb.LiveView do
  @behaviour Skeleton.Phoenix.LiveView

  import Phoenix.LiveView, only: [put_flash: 3, redirect: 2]

  defmacro __using__(_) do
    quote do
      use Skeleton.Phoenix.LiveView, live_view: AppWeb.LiveView
    end
  end

  @impl true
  def is_authenticated(socket), do: socket.assigns[:current_user]

  @impl true
  def fallback(socket, :unauthorized) do
    socket
    |> put_flash(:error, "You don't have access to this page")
    |> redirect(to: "/")
  end

  def fallback(socket, :not_found) do
    put_flash(socket, :error, "Record not found")
  end

  def fallback(socket, _error) do
    socket
    |> put_flash(:error, "Something went wrong")
    |> redirect(to: "/")
  end
end
```

Add it to your application's `live_view` definition, **after** `use Phoenix.LiveView`:

```elixir
# lib/app_web.ex

defmodule AppWeb do
  def live_view do
    quote do
      use Phoenix.LiveView, layout: {AppWeb.Layouts, :app}

      use AppWeb.LiveView

      unquote(html_helpers())
    end
  end
end
```

`layout` and `html_helpers/0` are whatever your application already has.

The redirect target must be a page that doesn't produce the same error, otherwise you get a loop.

## Creating LiveViews

`App.Accounts` below stands for a context in your application.

```elixir
# lib/app_web/live/user_live.ex

defmodule AppWeb.UserLive do
  use AppWeb, :live_view

  alias App.Accounts

  @impl true
  def mount(_params, session, socket) do
    session
    |> Accounts.get_user_from_session()
    |> assign_value(socket, :current_user)
    |> ensure_authenticated()
    |> step(&assign(&1, :users, []))
    |> step(:connected, &load_users/1)
    |> ok()
  end

  @impl true
  def handle_event("delete", %{"id" => id}, socket) do
    socket
    |> ensure_authenticated()
    |> step(&load_user(&1, id))
    |> step(&authorize_deletion/1)
    |> step(&delete/1)
    |> noreply()
  end

  @impl true
  def render(assigns) do
    ~H"""
    <ul>
      <li :for={user <- @users}>
        {user.name}
        <button phx-click="delete" phx-value-id={user.id}>Delete</button>
      </li>
    </ul>
    """
  end

  defp load_users(socket) do
    Accounts.list_users()
    |> assign_value(socket, :users)
  end

  defp load_user(socket, id) do
    case Accounts.get_user(id) do
      nil -> {:error, socket, :not_found}
      user -> assign(socket, :user, user)
    end
  end

  defp authorize_deletion(socket) do
    if socket.assigns.current_user.admin do
      socket
    else
      {:error, socket, :unauthorized}
    end
  end

  defp delete(socket) do
    {:ok, _user} = Accounts.delete_user(socket.assigns.user)
    load_users(socket)
  end
end
```

The `{user.name}` syntax and the `:for` attribute depend on your `phoenix_live_view` version; on older versions use `<%= %>`.

## The pipeline

### Values

Each step receives the socket and returns one of these values:

| Value | Meaning | Following steps | At the output |
| --- | --- | --- | --- |
| `socket` | all good | run | the socket is used as is |
| `{:skip, socket}` | stop early, without error | skipped | the socket is used as is |
| `{:error, socket, error}` | failed | skipped | `fallback(socket, error)` is called |

A two-element tuple, such as `{:error, reason}`, is not recognized as an error.

### Available functions

| Function | What it does |
| --- | --- |
| `ensure_authenticated/1` | fails with `:unauthorized` if there is no authenticated user |
| `ensure_not_authenticated/1` | fails with `:unauthorized` if there is an authenticated user |
| `step/2` | runs a step |
| `step(socket, :connected, fun)` | runs the step only when the socket is connected |
| `step(socket, :disconnected, fun)` | runs the step only on the initial HTTP render |
| `assign_value(value, socket, key)` | does the `assign`, taking the value first |
| `ok/1` | finishes with `{:ok, socket}` (`mount`) |
| `noreply/1` | finishes with `{:noreply, socket}` (`handle_event`, `handle_params`, `handle_info`) |
| `resolve/1` | finishes returning just the socket |
| `resolve/2` | runs one last function, only when the socket is connected, and returns its result |

The full reference is in the documentation of `Skeleton.Phoenix.LiveView`.

## Things to watch out for

- **`fallback/2` must block access.** If it returns the socket without redirecting, `mount` succeeds and the page is rendered.
- **Protect every callback.** `ensure_authenticated/1` in `mount` does not protect `handle_event`.
- **`fallback/2` must cover every error** your pipeline produces; an error without a clause raises `FunctionClauseError`.
- **`ensure_*` comes before `:skip`.** `ensure_authenticated/1` and `ensure_not_authenticated/1` don't accept `{:skip, socket}`.

## Claude Skill

The library ships with a [Claude Skill](https://github.com/skeleton-elixir/skeleton_phoenix_live_view/tree/master/skills/skeleton-phoenix-live-view-lib) covering installation, configuration, usage, testing, and troubleshooting. After `mix deps.get`, at the root of your application, create a symbolic link (it follows dependency updates):

```bash
mkdir -p .claude/skills
ln -s ../../deps/skeleton_phoenix_live_view/skills/skeleton-phoenix-live-view-lib .claude/skills/skeleton-phoenix-live-view-lib
```

Or copy it, if you prefer to version the content in your repository:

```bash
mkdir -p .claude/skills
cp -R deps/skeleton_phoenix_live_view/skills/skeleton-phoenix-live-view-lib .claude/skills/
```

## Development

```bash
mix deps.get
mix test
mix docs
```

The versions locked in `mix.lock` require a recent Elixir; the version used for development is in `.tool-versions`.
