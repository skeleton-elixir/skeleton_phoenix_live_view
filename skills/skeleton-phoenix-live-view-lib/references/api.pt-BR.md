[English](api.md) | [Português (Brasil)](api.pt-BR.md)

# Referência da API

## Valores do pipeline

| Valor | Etapas seguintes | Saída |
| --- | --- | --- |
| `socket` | executadas | usa o socket |
| `{:skip, socket}` | ignoradas | usa o socket |
| `{:error, socket, erro}` | ignoradas | chama `fallback(socket, erro)` |

## Macro

### `use Skeleton.Phoenix.LiveView, live_view: MeuModulo`

Injeta as funções abaixo (públicas) no módulo. `:live_view` é o módulo que
implementa o behaviour; sem a opção, a compilação falha com
`Live view required`. Exige `assign/3` importado antes.

## Callbacks do behaviour

- `is_authenticated(socket)`: qualquer valor "verdadeiro" significa autenticado.
- `fallback(socket, erro)`: trata o erro e devolve um socket. Não devolva
  `{:ok, _}` nem `{:noreply, _}`: a saída já faz o embrulho.

## Funções injetadas

| Função | Recebe `socket` | Recebe `:skip` | Recebe `:error` |
| --- | --- | --- | --- |
| `ensure_authenticated(p)` | socket, ou erro `:unauthorized` sem usuário | **não suportado** (quebra) | repassa |
| `ensure_not_authenticated(p)` | erro `:unauthorized` se houver usuário | **não suportado** (quebra) | repassa |
| `step(p, fun)` | `fun.(socket)` | repassa | repassa |
| `step(p, :connected, fun)` | `fun` só conectado | repassa | repassa |
| `step(p, :disconnected, fun)` | `fun` só desconectado | repassa | repassa |
| `ok(p)` | `{:ok, socket}` | `{:ok, socket}` | `{:ok, fallback(...)}` |
| `noreply(p)` | `{:noreply, socket}` | `{:noreply, socket}` | `{:noreply, fallback(...)}` |
| `resolve(p)` | socket | socket | `fallback(...)` |
| `resolve(p, fun)` | `fun.(socket)` se conectado, senão socket | socket | `fallback(...)` |

### `assign_value(valor, socket, chave)`

`assign(socket, chave, valor)` com o valor primeiro. Aceita **somente** um
`%Phoenix.LiveView.Socket{}`; com `{:skip, _}` ou `{:error, _, _}` levanta
`FunctionClauseError`. Use dentro de uma etapa:

```elixir
defp load_users(socket) do
  Accounts.list_users()
  |> assign_value(socket, :users)
end
```

### `:connected` e `:disconnected`

O `mount` roda duas vezes: no render HTTP (desconectado) e no WebSocket
(conectado). Use `:connected` para assinaturas, timers e consultas que podem
esperar. Os assigns usados no `render` precisam existir nas duas passagens:
defina valores iniciais antes.

### `resolve/1` e `resolve/2`

Não devolvem tupla. Em `resolve/2`, o resultado de `fun` sai como está: se o
callback do LiveView exige `{:noreply, socket}`, `fun` precisa devolver isso, e
desconectado ou em erro o retorno é um socket puro. Prefira `step` + `ok` /
`noreply`.

## Funções públicas do módulo `Skeleton.Phoenix.LiveView`

São a implementação das injetadas; normalmente não são chamadas diretamente.

- `do_ensure_authenticated(live_view, socket)`
- `do_ensure_not_authenticated(live_view, socket)`
- `unauthorized(socket)`: devolve `{:error, socket, :unauthorized}`.
- `step(:connected | :disconnected, socket, fun)` (note a ordem dos argumentos).
- `resolve(socket, fun)`

## Limitações

- `ensure_*` não aceitam `{:skip, socket}` (normalmente `BadMapError`, quando
  `is_authenticated/1` lê `socket.assigns`).
- `{:error, motivo}` não é reconhecido: passa adiante como se fosse socket, e
  `ok/1` devolve `{:ok, {:error, motivo}}`.
- Não há verificação de permissão, carregamento de usuário nem integração com
  `on_mount`.
- Exceções dentro de uma etapa não são capturadas; `fallback/2` só trata
  `{:error, socket, erro}`.
