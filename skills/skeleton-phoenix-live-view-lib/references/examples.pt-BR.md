[English](examples.md) | [Português (Brasil)](examples.pt-BR.md)

# Exemplos completos

Compilados e testados juntos, com um contexto `App.Accounts` fictício
(`get_user/1` devolve o usuário ou `nil`; `list_users/0`; `delete_user/1`
devolve `{:ok, user}`). Configuração, hook e rotas estão no [`SKILL.pt-BR.md`](../SKILL.pt-BR.md).

## LiveView com mount, handle_params, handle_event e handle_info

```elixir
defmodule AppWeb.UsersLive do
  use AppWeb, :live_view

  alias App.Accounts

  @impl true
  def mount(_params, _session, socket) do
    socket
    |> ensure_authenticated()
    |> step(&assign(&1, users: [], filter: nil))
    |> step(:connected, &load_users/1)
    |> ok()
  end

  @impl true
  def handle_params(params, _uri, socket) do
    socket
    |> ensure_authenticated()
    |> step(&assign(&1, :filter, params["filter"]))
    |> noreply()
  end

  @impl true
  def handle_event("delete", %{"id" => id}, socket) do
    socket
    |> ensure_authenticated()
    |> step(&ensure_admin/1)
    |> step(&load_user(&1, id))
    |> step(&delete/1)
    |> noreply()
  end

  def handle_event("rename", %{"name" => name}, socket) do
    socket
    |> ensure_authenticated()
    |> step(fn socket ->
      if name == "", do: {:error, socket, {:validation, "Informe o nome"}}, else: socket
    end)
    |> noreply()
  end

  @impl true
  def handle_info(:reload, socket) do
    socket
    |> ensure_authenticated()
    |> step(&load_users/1)
    |> noreply()
  end

  @impl true
  def render(assigns) do
    ~H"""
    <p id="filter">{@filter}</p>
    <ul>
      <li :for={user <- @users} id={"user-#{user.id}"}>
        {user.name}
        <button phx-click="delete" phx-value-id={user.id}>Excluir</button>
      </li>
    </ul>
    """
  end

  defp load_users(socket) do
    Accounts.list_users()
    |> assign_value(socket, :users)
  end

  defp ensure_admin(socket) do
    if socket.assigns.current_user.admin,
      do: socket,
      else: {:error, socket, :forbidden}
  end

  defp load_user(socket, id) do
    case Accounts.get_user(id) do
      nil -> {:error, socket, :not_found}
      user -> assign(socket, :user, user)
    end
  end

  defp delete(socket) do
    {:ok, deleted} = Accounts.delete_user(socket.assigns.user)
    assign(socket, :users, Enum.reject(socket.assigns.users, &(&1.id == deleted.id)))
  end
end
```

Em uma falha real de `delete_user/1` (`{:error, changeset}`), use `case` e
devolva `{:error, socket, {:validation, "..."}}` em vez de casar só com `:ok`.

## Página pública (destino do fallback)

```elixir
defmodule AppWeb.HomeLive do
  use AppWeb, :live_view

  @impl true
  def render(assigns), do: ~H|<p>início</p>|
end
```

## Login: só para visitantes

```elixir
defmodule AppWeb.LoginLive do
  use AppWeb, :live_view

  @impl true
  def mount(_params, _session, socket) do
    socket
    |> ensure_not_authenticated()
    |> ok()
  end

  @impl true
  def render(assigns), do: ~H"<p>login</p>"
end
```

## LiveComponent

Requer `current_user` passado pelo LiveView pai: o componente não herda os
assigns dele.

```elixir
defmodule AppWeb.CounterComponent do
  use AppWeb, :live_component

  @impl true
  def update(assigns, socket) do
    socket
    |> assign(assigns)
    |> ensure_authenticated()
    |> step(&assign(&1, :count, 0))
    |> ok()
  end

  @impl true
  def handle_event("inc", _params, socket) do
    socket
    |> ensure_authenticated()
    |> step(&assign(&1, :count, &1.assigns.count + 1))
    |> noreply()
  end

  @impl true
  def render(assigns), do: ~H|<button phx-click="inc" phx-target={@myself}>{@count}</button>|
end
```

```heex
<.live_component module={AppWeb.CounterComponent} id="counter" current_user={@current_user} />
```

## Encerrar cedo com `:skip`

Coloque depois das proteções:

```elixir
socket
|> ensure_authenticated()
|> step(fn socket ->
  if socket.assigns.users == [], do: {:skip, socket}, else: socket
end)
|> step(&assign(&1, :selected, hd(&1.assigns.users)))
|> noreply()
```
