---
name: skeleton-phoenix-live-view-lib
description: Instala, configura e usa a biblioteca Elixir skeleton_phoenix_live_view (módulo Skeleton.Phoenix.LiveView). Use quando o usuário quiser adicionar ou configurar a biblioteca em um projeto Phoenix; escrever ou revisar mount, handle_params, handle_event, handle_info ou LiveComponent com pipelines ensure_authenticated, ensure_not_authenticated, step, assign_value, ok, noreply ou resolve; implementar is_authenticated/1 ou fallback/2; testar esses LiveViews; ou depurar erros como "Live view required", "undefined function assign/3", "fallback/2 is undefined", "defp step/2 already defined as def", loop de redirecionamento ou KeyError de assign depois de um erro no mount.
---

[English](SKILL.md) | [Português (Brasil)](SKILL.pt-BR.md)

# Skeleton Phoenix Live View

A biblioteca encadeia as etapas de um LiveView em um pipeline: a primeira falha
interrompe as demais e o erro é tratado em um só lugar, o `fallback/2`.

```elixir
socket
|> ensure_authenticated()
|> step(&ensure_admin/1)
|> step(&load_user(&1, id))
|> step(&delete/1)
|> noreply()
```

A fonte da verdade é `deps/skeleton_phoenix_live_view/lib/skeleton/live_view.ex`.
Se ela divergir deste texto, vale o código.

## Referências

- [references/api.pt-BR.md](references/api.pt-BR.md): cada função, macro e callback, e as limitações.
- [references/examples.pt-BR.md](references/examples.pt-BR.md): LiveViews e LiveComponent completos.
- [references/testing-and-troubleshooting.pt-BR.md](references/testing-and-troubleshooting.pt-BR.md): testes, erros comuns e diagnóstico.

## Instalação

1. Adicione a dependência. Instale pelo GitHub: a versão `1.0.1` do Hex é
   antiga e não tem `step`, `ok` nem `noreply`.

   ```elixir
   # mix.exs
   {:skeleton_phoenix_live_view, github: "skeleton-elixir/skeleton_phoenix_live_view"}
   ```

2. Rode `mix deps.get`.

Requisitos declarados: Elixir `~> 1.8` e `phoenix_live_view >= 0.17.0`. Os
exemplos desta skill foram executados com Elixir 1.20.5 e LiveView 1.2.18; em
versões antigas, ajuste a sintaxe de HEEx (`{@x}`, `:for`) e `live_session`.
Não há nada para colocar em `config/*.exs` nem processo para supervisionar.

## Configuração

### 1. Crie o módulo do behaviour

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
    # O destino depende de haver usuário: mandar quem está logado para o
    # login (que usa ensure_not_authenticated) criaria um loop.
    destino = if is_authenticated(socket), do: "/", else: "/login"
    deny(socket, "Você não tem acesso a esta página", destino)
  end

  def fallback(socket, :forbidden), do: deny(socket, "Ação não permitida", "/")
  def fallback(socket, :not_found), do: deny(socket, "Registro não encontrado", "/users")

  # Erro recuperável: continua na página. Só use em etapas de handle_event.
  def fallback(socket, {:validation, message}), do: put_flash(socket, :error, message)

  # Qualquer erro não previsto também barra o acesso.
  def fallback(socket, _error), do: deny(socket, "Algo deu errado", "/")

  defp deny(socket, message, to) do
    socket
    |> put_flash(:error, message)
    |> redirect(to: to)
  end
end
```

`is_authenticated/1` pode devolver o próprio usuário: só `nil` e `false` contam
como não autenticado.

#### Regras de um `fallback/2` seguro

- **Redirecione.** Um erro interrompe o pipeline, não o LiveView. Sem
  redirecionamento, o `mount` termina com sucesso e a página é renderizada.
- **Tenha uma cláusula final** que também redirecione.
- **Só deixe de redirecionar em erros recuperáveis** produzidos em
  `handle_event`/`handle_info`, quando o usuário já podia ver a página. No
  `mount`, isso renderiza a página sem os assigns das etapas puladas.
- **Evite loops.** A página de destino não pode produzir o mesmo erro. Use um
  destino público e separe "não logado" (login) de "sem permissão" (início).

### 2. Inclua no `AppWeb`

Sempre **depois** de `use Phoenix.LiveView` ou `use Phoenix.LiveComponent`, que
importam o `assign/3` usado pelas funções injetadas. Adicione as duas linhas ao
seu `lib/app_web.ex`, mantendo o que já existe (`layout`, `html_helpers`):

```elixir
defmodule AppWeb do
  def live_view do
    quote do
      use Phoenix.LiveView
      use AppWeb.LiveView
    end
  end

  def live_component do
    quote do
      use Phoenix.LiveComponent
      use AppWeb.LiveView
    end
  end

  defmacro __using__(which), do: apply(__MODULE__, which, [])
end
```

(Em um `AppWeb` gerado pelo Phoenix, o `__using__/1` já existe.)

### 3. Atribua o usuário antes do pipeline

A biblioteca **não** carrega o usuário nem lê a sessão. Ela só pergunta ao seu
`is_authenticated/1`. Use um hook `on_mount` (ou o que o `phx.gen.auth` gerou,
ajustando `is_authenticated/1` para o assign dele, como `:current_scope`):

```elixir
defmodule AppWeb.UserAuth do
  import Phoenix.Component, only: [assign: 3]

  def on_mount(:assign_current_user, _params, session, socket) do
    {:cont, assign(socket, :current_user, App.Accounts.get_user(session["user_id"]))}
  end
end
```

```elixir
# lib/app_web/router.ex
live_session :default, on_mount: {AppWeb.UserAuth, :assign_current_user} do
  live "/", HomeLive
  live "/users", UsersLive
  live "/login", LoginLive
end
```

## Uso

| Callback | Comece com | Termine com |
| --- | --- | --- |
| `mount/3` | `ensure_authenticated/1` | `ok/1` |
| `handle_params/3` | `ensure_authenticated/1` | `noreply/1` |
| `handle_event/3` | `ensure_authenticated/1` e a checagem de permissão | `noreply/1` |
| `handle_info/2` | `ensure_authenticated/1` | `noreply/1` |
| `update/2` (LiveComponent) | `assign(assigns)` e a proteção | `ok/1` |

Em páginas públicas, omita a proteção; em login e cadastro, use
`ensure_not_authenticated/1`.

Cada etapa recebe o socket e devolve `socket` (continua), `{:skip, socket}`
(encerra sem erro) ou `{:error, socket, erro}` (vai para o `fallback/2`).
Converta `{:ok, _}` / `{:error, _}` dos contextos para um desses três valores.

Pontos que não podem ser esquecidos:

- Proteger o `mount` não protege `handle_event`: proteja cada um.
- Parâmetros de evento vêm do cliente e podem ser forjados. Valide o id e o
  direito do usuário sobre o registro em uma etapa; esconder o botão não basta.
- `check_permission` **não** faz parte desta biblioteca. Permissão é uma etapa
  sua (ou de outra biblioteca) que devolve o socket ou `{:error, socket, erro}`.

## Checklist de revisão

- [ ] `use` da biblioteca depois de `use Phoenix.LiveView`/`LiveComponent`.
- [ ] `fallback/2` (dois argumentos) com cláusula final que redireciona.
- [ ] Todo callback protegido começa com `ensure_*`, antes de qualquer `:skip`.
- [ ] Todo pipeline termina em `ok`, `noreply` ou `resolve`.
- [ ] Nenhuma etapa devolve tupla de dois elementos.
- [ ] Há teste para visitante, para usuário sem permissão e para o caminho feliz.
