[English](testing-and-troubleshooting.md) | [Português (Brasil)](testing-and-troubleshooting.pt-BR.md)

# Testes, erros comuns e diagnóstico

## Testes

Use `Phoenix.LiveViewTest` com o `ConnCase` da aplicação. O exemplo abaixo é
autossuficiente; em um projeto Phoenix, troque o cabeçalho por
`use AppWeb.ConnCase` e o `log_in/1` pelo seu helper. Versões recentes do
LiveView pedem `{:lazy_html, ">= 0.1.0", only: :test}` (as antigas, `floki`).

```elixir
defmodule AppWeb.UsersLiveTest do
  use ExUnit.Case, async: true

  import Phoenix.ConnTest
  import Phoenix.LiveViewTest

  @endpoint AppWeb.Endpoint

  defp log_in(user_id) do
    build_conn() |> Plug.Test.init_test_session(%{"user_id" => user_id})
  end

  test "visitante é redirecionado" do
    assert {:error, {:redirect, %{to: "/login"}}} = live(log_in(nil), "/users")
  end

  test "usuário logado não vê o login e não entra em loop" do
    assert {:error, {:redirect, %{to: "/"}}} = live(log_in("admin"), "/login")
    assert {:ok, _view, _html} = live(log_in("admin"), "/")
  end

  test "lista só depois de conectar; handle_params aplica o filtro" do
    html = log_in("admin") |> get("/users") |> html_response(200)
    refute html =~ "Ana"

    {:ok, view, html} = live(log_in("admin"), "/users?filter=ativos")
    assert html =~ "Ana"
    assert has_element?(view, "#filter", "ativos")
  end

  test "admin exclui" do
    {:ok, view, _} = live(log_in("admin"), "/users")
    view |> element("#user-comum button") |> render_click()
    refute has_element?(view, "#user-comum")
  end

  test "usuário comum não exclui" do
    {:ok, view, _} = live(log_in("comum"), "/users")

    assert {:error, {:redirect, %{to: "/"}}} =
             view |> element("#user-admin button") |> render_click()
  end

  test "registro inexistente, mesmo com o id forjado" do
    {:ok, view, _} = live(log_in("admin"), "/users")
    assert {:error, {:redirect, %{to: "/users"}}} = render_click(view, "delete", %{"id" => "x"})
  end

  test "erro de validação mostra flash sem redirecionar" do
    {:ok, view, _} = live(log_in("admin"), "/users")
    render_submit(view, "rename", %{"name" => ""})
    assert has_element?(view, "#user-admin")
  end

  test "handle_info recarrega" do
    {:ok, view, _} = live(log_in("admin"), "/users")
    send(view.pid, :reload)
    assert render(view) =~ "Bia"
  end

  test "fallback isolado" do
    socket = %Phoenix.LiveView.Socket{assigns: %{__changed__: %{}, flash: %{}}}
    socket = AppWeb.LiveView.fallback(socket, :unauthorized)
    assert {:redirect, %{to: "/login"}} = socket.redirected
  end

  test "LiveComponent: update e handle_event" do
    socket = %Phoenix.LiveView.Socket{assigns: %{__changed__: %{}, flash: %{}}}
    {:ok, socket} = AppWeb.CounterComponent.update(%{current_user: %{}, id: "c"}, socket)
    {:noreply, socket} = AppWeb.CounterComponent.handle_event("inc", %{}, socket)
    assert socket.assigns.count == 1
  end
end
```

O que testar em cada tela protegida: visitante, usuário sem permissão, id
forjado no evento e caminho feliz. Um redirecionamento aparece como
`{:error, {:redirect, %{to: ...}}}`.

## Erros comuns

| Sintoma | Causa | Correção |
| --- | --- | --- |
| `Live view required` | `use` sem `:live_view` | passe `live_view: AppWeb.LiveView` |
| `undefined function assign/3` | `use` da biblioteca antes de `use Phoenix.LiveView`, ou em módulo comum | mova para depois |
| `fallback/2 is undefined or private` | código antigo com `fallback/1` | implemente `fallback(socket, erro)` |
| `FunctionClauseError` em `fallback/2` | erro sem cláusula | acrescente a cláusula final |
| `defp step/2 already defined as def` | função sua com nome de função injetada (`step`, `ok`, `noreply`, `resolve`, `assign_value`, `ensure_*`) | renomeie a sua |
| `FunctionClauseError` em `step/3` | átomo diferente de `:connected`/`:disconnected` | corrija o átomo |
| `BadMapError` em `ensure_*` | recebeu `{:skip, socket}` | proteja antes da etapa que pula |
| `KeyError: key :x not found` após um erro no `mount` | `fallback/2` não redirecionou | redirecione, ou defina os assigns antes |
| Loop de redirecionamento | o destino produz o mesmo erro | destino público; separe login de início |

## Diagnóstico

- **Todo mundo é redirecionado:** o usuário não está no assign que
  `is_authenticated/1` lê. Confira o `on_mount`/`live_session` da rota.
- **Uma etapa não executa:** uma anterior devolveu `:skip` ou `:error`, ou ela
  é `:connected` e você está no render HTTP (ou em um teste com `%Socket{}`).
- **A página renderiza apesar de `:unauthorized`:** o `fallback/2` devolveu o
  socket sem redirecionar.
- **Retorno inválido do callback:** faltou `ok/1`/`noreply/1`, ou uma etapa
  devolveu `{:noreply, socket}` ou `{:error, motivo}`.
