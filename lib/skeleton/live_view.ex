defmodule Skeleton.Phoenix.LiveView do
  @moduledoc """
  Encadeia as etapas de um LiveView (`mount`, `handle_params`, `handle_event`,
  `handle_info`) em um pipeline único, com um só ponto de tratamento de erro.

  ## Configuração

  Crie um módulo na sua aplicação que implemente os dois callbacks deste
  behaviour, `c:is_authenticated/1` e `c:fallback/2`:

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

        def fallback(socket, _error) do
          socket
          |> put_flash(:error, "Algo deu errado")
          |> redirect(to: "/")
        end
      end

  Depois use esse módulo nos seus LiveViews, **sempre depois** de
  `use Phoenix.LiveView` (veja `__using__/1`):

      defmodule AppWeb.UserLive do
        use Phoenix.LiveView
        use AppWeb.LiveView

        @impl true
        def mount(_params, session, socket) do
          session
          |> App.Accounts.get_user_from_session()
          |> assign_value(socket, :current_user)
          |> ensure_authenticated()
          |> step(&assign(&1, :page_title, "Usuários"))
          |> ok()
        end
      end

  ## Valores do pipeline

  Cada etapa recebe e devolve um destes três valores:

  | Valor | Significado | Etapas seguintes | Na saída (`ok/1`, `noreply/1`, `resolve/1`) |
  | --- | --- | --- | --- |
  | `socket` | tudo certo | são executadas | o socket é usado como está |
  | `{:skip, socket}` | encerrar antes, sem erro | são ignoradas | o socket é usado como está |
  | `{:error, socket, erro}` | falhou | são ignoradas | `c:fallback/2` é chamado com `socket` e `erro` |

  `erro` pode ser qualquer termo. A própria biblioteca só produz
  `:unauthorized`, em `ensure_authenticated/1` e `ensure_not_authenticated/1`;
  os demais erros vêm das suas etapas.

  As funções `ensure_authenticated/1` e `ensure_not_authenticated/1` são a
  exceção à tabela: elas repassam `{:error, socket, erro}`, mas **não aceitam**
  `{:skip, socket}`. Chame-as antes de qualquer etapa que possa devolver
  `:skip`.

  Uma tupla de dois elementos, como `{:error, motivo}`, **não** é reconhecida
  como erro: ela é tratada como se fosse o socket. Converta o retorno dos seus
  contextos para um dos três valores acima.

  ## O `fallback/2` precisa barrar o acesso

  Um erro interrompe o pipeline, mas não interrompe o LiveView. Se o
  `c:fallback/2` devolver o socket sem redirecionar, o `mount` termina com
  sucesso e a página é renderizada. Em caso de `:unauthorized`, redirecione
  (`redirect/2` ou `push_navigate/2`).

  Da mesma forma, a proteção vale apenas para o callback que a chama: proteger o
  `mount` não protege os `handle_event`.
  """

  import Phoenix.LiveView

  @typedoc "Valor que percorre o pipeline."
  @type pipeline ::
          Phoenix.LiveView.Socket.t()
          | {:skip, Phoenix.LiveView.Socket.t()}
          | {:error, Phoenix.LiveView.Socket.t(), any}

  # Callbacks

  @doc """
  Informa se há um usuário autenticado no socket.

  Qualquer valor diferente de `nil` e `false` conta como autenticado, então é
  possível devolver o próprio usuário:

      def is_authenticated(socket), do: socket.assigns[:current_user]
  """
  @callback is_authenticated(Phoenix.LiveView.Socket.t()) :: as_boolean(term())

  @doc """
  Trata o erro de um pipeline interrompido.

  Recebe o socket e o termo de erro de `{:error, socket, erro}` e deve devolver
  um socket. É chamado por `ok/1`, `noreply/1`, `resolve/1` e `resolve/2`.

      def fallback(socket, :unauthorized), do: redirect(socket, to: "/")
      def fallback(socket, _error), do: put_flash(socket, :error, "Algo deu errado")
  """
  @callback fallback(Phoenix.LiveView.Socket.t(), any) :: Phoenix.LiveView.Socket.t()

  @doc """
  Injeta as funções de pipeline no módulo que chama `use`.

  ## Opções

    * `:live_view` (obrigatória) - módulo que implementa este behaviour. Sem ela
      a compilação falha com `"Live view required"`.

  O módulo precisa ter `assign/3` importado antes do `use`, o que
  `use Phoenix.LiveView` (ou `use Phoenix.LiveComponent`) já faz.

  ## Funções injetadas

  Abaixo, "pipeline" é qualquer um dos três valores de `t:pipeline/0`. As
  funções injetadas são públicas no seu módulo.

  ### Proteção

    * `ensure_authenticated(socket)` - devolve o socket quando
      `c:is_authenticated/1` é verdadeiro; caso contrário
      `{:error, socket, :unauthorized}`. Repassa erros anteriores.
    * `ensure_not_authenticated(socket)` - o inverso: falha quando há usuário
      autenticado. Útil em páginas de login e cadastro.

  Nenhuma das duas aceita `{:skip, socket}`.

  ### Etapas

    * `step(pipeline, fun)` - chama `fun.(socket)` e devolve o resultado.
    * `step(pipeline, :connected, fun)` - chama `fun` somente com o socket
      conectado (WebSocket); no render HTTP inicial o socket passa direto.
    * `step(pipeline, :disconnected, fun)` - chama `fun` somente no render HTTP
      inicial, antes da conexão.
    * `assign_value(valor, socket, chave)` - o mesmo que
      `assign(socket, chave, valor)`, com o valor como primeiro argumento.
      Aceita apenas um socket, não uma tupla do pipeline.

  Em todas as formas de `step`, `:skip` e `:error` são repassados sem chamar
  `fun`.

      socket
      |> step(fn socket ->
        if socket.assigns.users == [], do: {:skip, socket}, else: socket
      end)
      |> step(:connected, &subscribe/1)
      |> noreply()

  ### Saída

    * `ok(pipeline)` - devolve `{:ok, socket}`, para `mount/3`.
    * `noreply(pipeline)` - devolve `{:noreply, socket}`, para `handle_event/3`,
      `handle_params/3` e `handle_info/2`.
    * `resolve(pipeline)` - devolve apenas o socket.
    * `resolve(pipeline, fun)` - chama `fun.(socket)` somente com o socket
      conectado e devolve o resultado **sem** embrulhar em tupla; desconectado,
      devolve o socket.

  Nas quatro, um erro passa por `c:fallback/2`; em `resolve/2`, `fun` não é
  chamada quando há erro ou `:skip`.
  """
  defmacro __using__(opts) do
    alias Skeleton.Phoenix.LiveView

    quote do
      @live_view unquote(opts[:live_view]) || raise("Live view required")

      # Ensure authenticated
      #
      # Falha com {:error, socket, :unauthorized} quando não há usuário.
      # Não há cláusula para {:skip, socket}.

      def ensure_authenticated({:error, socket, error}), do: {:error, socket, error}
      def ensure_authenticated(socket), do: LiveView.do_ensure_authenticated(@live_view, socket)

      # Ensure not authenticated
      #
      # O inverso do anterior: falha quando há usuário autenticado.

      def ensure_not_authenticated({:error, socket, error}), do: {:error, socket, error}

      def ensure_not_authenticated(socket),
        do: LiveView.do_ensure_not_authenticated(@live_view, socket)

      # Assign value
      #
      # O valor vem primeiro para encadear o retorno de uma consulta com o pipe.
      # `assign/3` é o importado no módulo que fez o `use`.

      def assign_value(value, %Phoenix.LiveView.Socket{} = socket, key),
        do: assign(socket, key, value)

      # Step
      #
      # Só o socket "limpo" chega ao callback; :error e :skip são repassados.

      def step({:error, socket, error}, _), do: {:error, socket, error}
      def step({:skip, socket}, _callback), do: {:skip, socket}
      def step(socket, callback), do: callback.(socket)

      def step({:error, socket, error}, :connected, _callback), do: {:error, socket, error}
      def step({:skip, socket}, :connected, _callback), do: {:skip, socket}
      def step(socket, :connected, callback), do: LiveView.step(:connected, socket, callback)

      def step({:error, socket, error}, :disconnected, _callback), do: {:error, socket, error}
      def step({:skip, socket}, :disconnected, _callback), do: {:skip, socket}

      def step(socket, :disconnected, callback),
        do: LiveView.step(:disconnected, socket, callback)

      # Ok
      #
      # Saída do mount/3. O fallback é aplicado aqui.

      def ok({:error, socket, error}), do: {:ok, @live_view.fallback(socket, error)}
      def ok({:skip, socket}), do: {:ok, socket}
      def ok(socket), do: {:ok, socket}

      # Noreply
      #
      # Saída de handle_event/3, handle_params/3 e handle_info/2.

      def noreply({:error, socket, error}), do: {:noreply, @live_view.fallback(socket, error)}
      def noreply({:skip, socket}), do: {:noreply, socket}
      def noreply(socket), do: {:noreply, socket}

      # Resolve
      #
      # resolve/1 devolve o socket sem tupla. resolve/2 também executa uma última
      # etapa, apenas com o socket conectado.

      def resolve({:error, socket, error}), do: @live_view.fallback(socket, error)
      def resolve({:skip, socket}), do: socket
      def resolve(socket), do: socket

      def resolve({:error, socket, error}, _), do: @live_view.fallback(socket, error)
      def resolve({:skip, socket}, _callback), do: socket
      def resolve(socket, callback), do: LiveView.resolve(socket, callback)
    end
  end

  # Do ensure authenticated

  @doc """
  Implementação de `ensure_authenticated/1`.

  Devolve o socket quando `live_view.is_authenticated(socket)` é verdadeiro;
  caso contrário, `{:error, socket, :unauthorized}`.
  """
  @spec do_ensure_authenticated(module, Phoenix.LiveView.Socket.t()) ::
          Phoenix.LiveView.Socket.t() | {:error, Phoenix.LiveView.Socket.t(), :unauthorized}
  def do_ensure_authenticated(live_view, socket) do
    if live_view.is_authenticated(socket) do
      socket
    else
      unauthorized(socket)
    end
  end

  # Do ensure not authenticated

  @doc """
  Implementação de `ensure_not_authenticated/1`.

  Devolve `{:error, socket, :unauthorized}` quando
  `live_view.is_authenticated(socket)` é verdadeiro; caso contrário, o socket.
  """
  @spec do_ensure_not_authenticated(module, Phoenix.LiveView.Socket.t()) ::
          Phoenix.LiveView.Socket.t() | {:error, Phoenix.LiveView.Socket.t(), :unauthorized}
  def do_ensure_not_authenticated(live_view, socket) do
    if live_view.is_authenticated(socket) do
      unauthorized(socket)
    else
      socket
    end
  end

  # Return unauthorized

  @doc """
  Monta o erro de acesso negado do pipeline.

      iex> socket = %Phoenix.LiveView.Socket{}
      iex> Skeleton.Phoenix.LiveView.unauthorized(socket) == {:error, socket, :unauthorized}
      true
  """
  @spec unauthorized(Phoenix.LiveView.Socket.t()) ::
          {:error, Phoenix.LiveView.Socket.t(), :unauthorized}
  def unauthorized(socket) do
    {:error, socket, :unauthorized}
  end

  # Step

  @doc """
  Implementação de `step/3`: chama `callback` conforme o estado da conexão.

  Com `:connected`, só quando `Phoenix.LiveView.connected?/1` é verdadeiro; com
  `:disconnected`, só quando é falso. Nos outros casos devolve o socket.

      iex> socket = %Phoenix.LiveView.Socket{}
      iex> Skeleton.Phoenix.LiveView.step(:connected, socket, fn _ -> :executou end) == socket
      true
      iex> Skeleton.Phoenix.LiveView.step(:disconnected, socket, fn _ -> :executou end)
      :executou
  """
  @spec step(
          :connected | :disconnected,
          Phoenix.LiveView.Socket.t(),
          (Phoenix.LiveView.Socket.t() ->
             result)
        ) ::
          result | Phoenix.LiveView.Socket.t()
        when result: var
  def step(:connected, socket, callback) do
    if connected?(socket) do
      callback.(socket)
    else
      socket
    end
  end

  def step(:disconnected, socket, callback) do
    if connected?(socket) do
      socket
    else
      callback.(socket)
    end
  end

  # Resolve

  @doc """
  Implementação de `resolve/2`: chama `callback` somente com o socket conectado;
  caso contrário, devolve o socket.

      iex> socket = %Phoenix.LiveView.Socket{}
      iex> Skeleton.Phoenix.LiveView.resolve(socket, fn _ -> :executou end) == socket
      true
  """
  @spec resolve(Phoenix.LiveView.Socket.t(), (Phoenix.LiveView.Socket.t() -> result)) ::
          result | Phoenix.LiveView.Socket.t()
        when result: var
  def resolve(socket, callback) do
    if connected?(socket) do
      callback.(socket)
    else
      socket
    end
  end
end
