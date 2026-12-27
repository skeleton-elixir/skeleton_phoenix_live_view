[English](README.md) | [Português (Brasil)](README.pt-BR.md)

# Sobre o Skeleton Phoenix Live View

O Skeleton Phoenix Live View é um facilitador para criação de LiveViews na sua aplicação, permitindo que você tenha métodos enxutos e autoexplicativos.

Em vez de repetir `case` e `if` em cada `mount` e `handle_event`, você encadeia etapas em um pipeline. A primeira etapa que falha interrompe as demais, e o erro é tratado em um único lugar:

```elixir
socket
|> ensure_authenticated()
|> step(&carregar_usuario(&1, id))
|> step(&autorizar_exclusao/1)
|> step(&excluir/1)
|> noreply()
```

## Instalação

```elixir
# mix.exs

def deps do
  [
    {:skeleton_phoenix_live_view, github: "skeleton-elixir/skeleton_phoenix_live_view"}
  ]
end
```

> A versão publicada no Hex (`1.0.1`) é anterior à API descrita aqui: ela não tem `step`, `ok`, `noreply` nem `fallback/2` em erros de saída. Por isso, instale pelo GitHub.

Requer Elixir `~> 1.8` e `phoenix_live_view >= 0.17.0`. A versão do `phoenix_live_view` escolhida pela sua aplicação pode exigir um Elixir mais novo.

## Configuração

Crie o módulo que implementa o behaviour. Ele responde a duas perguntas: há um usuário autenticado (`is_authenticated/1`) e o que fazer quando o pipeline falha (`fallback/2`).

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
    |> put_flash(:error, "Você não tem acesso a esta página")
    |> redirect(to: "/")
  end

  def fallback(socket, :not_found) do
    put_flash(socket, :error, "Registro não encontrado")
  end

  def fallback(socket, _error) do
    socket
    |> put_flash(:error, "Algo deu errado")
    |> redirect(to: "/")
  end
end
```

Inclua-o na definição de `live_view` da sua aplicação, **depois** de `use Phoenix.LiveView`:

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

`layout` e `html_helpers/0` são os que a sua aplicação já tiver.

O destino do redirecionamento precisa ser uma página que não produza o mesmo erro, senão há um loop.

## Criando os LiveViews

`App.Accounts` abaixo representa um contexto da sua aplicação.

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
    |> step(:connected, &carregar_usuarios/1)
    |> ok()
  end

  @impl true
  def handle_event("delete", %{"id" => id}, socket) do
    socket
    |> ensure_authenticated()
    |> step(&carregar_usuario(&1, id))
    |> step(&autorizar_exclusao/1)
    |> step(&excluir/1)
    |> noreply()
  end

  @impl true
  def render(assigns) do
    ~H"""
    <ul>
      <li :for={user <- @users}>
        {user.name}
        <button phx-click="delete" phx-value-id={user.id}>Excluir</button>
      </li>
    </ul>
    """
  end

  defp carregar_usuarios(socket) do
    Accounts.list_users()
    |> assign_value(socket, :users)
  end

  defp carregar_usuario(socket, id) do
    case Accounts.get_user(id) do
      nil -> {:error, socket, :not_found}
      user -> assign(socket, :user, user)
    end
  end

  defp autorizar_exclusao(socket) do
    if socket.assigns.current_user.admin do
      socket
    else
      {:error, socket, :unauthorized}
    end
  end

  defp excluir(socket) do
    {:ok, _user} = Accounts.delete_user(socket.assigns.user)
    carregar_usuarios(socket)
  end
end
```

A sintaxe `{user.name}` e o atributo `:for` dependem da versão do `phoenix_live_view`; em versões antigas use `<%= %>`.

## O pipeline

### Valores

Cada etapa recebe o socket e devolve um destes valores:

| Valor | Significado | Etapas seguintes | Na saída |
| --- | --- | --- | --- |
| `socket` | tudo certo | são executadas | o socket é usado como está |
| `{:skip, socket}` | encerrar antes, sem erro | são ignoradas | o socket é usado como está |
| `{:error, socket, erro}` | falhou | são ignoradas | `fallback(socket, erro)` é chamado |

Uma tupla de dois elementos, como `{:error, motivo}`, não é reconhecida como erro.

### Funções disponíveis

| Função | O que faz |
| --- | --- |
| `ensure_authenticated/1` | falha com `:unauthorized` se não houver usuário autenticado |
| `ensure_not_authenticated/1` | falha com `:unauthorized` se houver usuário autenticado |
| `step/2` | executa uma etapa |
| `step(socket, :connected, fun)` | executa a etapa só com o socket conectado |
| `step(socket, :disconnected, fun)` | executa a etapa só no render HTTP inicial |
| `assign_value(valor, socket, chave)` | faz o `assign` recebendo o valor primeiro |
| `ok/1` | encerra com `{:ok, socket}` (`mount`) |
| `noreply/1` | encerra com `{:noreply, socket}` (`handle_event`, `handle_params`, `handle_info`) |
| `resolve/1` | encerra devolvendo só o socket |
| `resolve/2` | executa uma última função, só com o socket conectado, e devolve o resultado dela |

A referência completa está na documentação de `Skeleton.Phoenix.LiveView`.

## Cuidados

- **O `fallback/2` precisa barrar o acesso.** Se ele devolver o socket sem redirecionar, o `mount` termina com sucesso e a página é renderizada.
- **Proteja cada callback.** `ensure_authenticated/1` no `mount` não protege os `handle_event`.
- **`fallback/2` deve cobrir todos os erros** que o seu pipeline produz; um erro sem cláusula gera `FunctionClauseError`.
- **`ensure_*` vem antes de `:skip`.** As funções `ensure_authenticated/1` e `ensure_not_authenticated/1` não aceitam `{:skip, socket}`.

## Skill para o Claude

A biblioteca traz uma [Claude Skill](https://github.com/skeleton-elixir/skeleton_phoenix_live_view/tree/master/skills/skeleton-phoenix-live-view-lib) com instalação, configuração, uso, testes e solução de problemas. Depois de `mix deps.get`, na raiz da sua aplicação, crie um link simbólico (acompanha as atualizações da dependência):

```bash
mkdir -p .claude/skills
ln -s ../../deps/skeleton_phoenix_live_view/skills/skeleton-phoenix-live-view-lib .claude/skills/skeleton-phoenix-live-view-lib
```

Ou copie, se preferir versionar o conteúdo no seu repositório:

```bash
mkdir -p .claude/skills
cp -R deps/skeleton_phoenix_live_view/skills/skeleton-phoenix-live-view-lib .claude/skills/
```

## Desenvolvimento

```bash
mix deps.get
mix test
mix docs
```

As versões travadas no `mix.lock` exigem um Elixir recente; a versão usada no desenvolvimento está em `.tool-versions`.
