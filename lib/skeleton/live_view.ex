defmodule Skeleton.Phoenix.LiveView do
  @moduledoc """
  Chains the steps of a LiveView (`mount`, `handle_params`, `handle_event`,
  `handle_info`) into a single pipeline, with a single place to handle errors.

  ## Configuration

  Create a module in your application that implements the two callbacks of this
  behaviour, `c:is_authenticated/1` and `c:fallback/2`:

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

        def fallback(socket, _error) do
          socket
          |> put_flash(:error, "Something went wrong")
          |> redirect(to: "/")
        end
      end

  Then use that module in your LiveViews, **always after**
  `use Phoenix.LiveView` (see `__using__/1`):

      defmodule AppWeb.UserLive do
        use Phoenix.LiveView
        use AppWeb.LiveView

        @impl true
        def mount(_params, session, socket) do
          session
          |> App.Accounts.get_user_from_session()
          |> assign_value(socket, :current_user)
          |> ensure_authenticated()
          |> step(&assign(&1, :page_title, "Users"))
          |> ok()
        end
      end

  ## Pipeline values

  Each step receives and returns one of these three values:

  | Value | Meaning | Following steps | At the output (`ok/1`, `noreply/1`, `resolve/1`) |
  | --- | --- | --- | --- |
  | `socket` | all good | run | the socket is used as is |
  | `{:skip, socket}` | stop early, without error | skipped | the socket is used as is |
  | `{:error, socket, error}` | failed | skipped | `c:fallback/2` is called with `socket` and `error` |

  `error` can be any term. The library itself only produces `:unauthorized`, in
  `ensure_authenticated/1` and `ensure_not_authenticated/1`; the other errors
  come from your steps.

  `ensure_authenticated/1` and `ensure_not_authenticated/1` are the exception to
  the table: they pass `{:error, socket, error}` on, but **do not accept**
  `{:skip, socket}`. Call them before any step that may return `:skip`.

  A two-element tuple, such as `{:error, reason}`, is **not** recognized as an
  error: it is treated as if it were the socket. Convert what your contexts
  return into one of the three values above.

  ## `fallback/2` must block access

  An error stops the pipeline, but it does not stop the LiveView. If
  `c:fallback/2` returns the socket without redirecting, `mount` succeeds and the
  page is rendered. On `:unauthorized`, redirect (`redirect/2` or
  `push_navigate/2`).

  Likewise, the protection only applies to the callback that calls it: protecting
  `mount` does not protect `handle_event`.
  """

  import Phoenix.LiveView

  @typedoc "Value that flows through the pipeline."
  @type pipeline ::
          Phoenix.LiveView.Socket.t()
          | {:skip, Phoenix.LiveView.Socket.t()}
          | {:error, Phoenix.LiveView.Socket.t(), any}

  # Callbacks

  @doc """
  Tells whether there is an authenticated user in the socket.

  Any value other than `nil` and `false` counts as authenticated, so you can
  return the user itself:

      def is_authenticated(socket), do: socket.assigns[:current_user]
  """
  @callback is_authenticated(Phoenix.LiveView.Socket.t()) :: as_boolean(term())

  @doc """
  Handles the error of an interrupted pipeline.

  Receives the socket and the error term from `{:error, socket, error}` and must
  return a socket. It is called by `ok/1`, `noreply/1`, `resolve/1`, and
  `resolve/2`.

      def fallback(socket, :unauthorized), do: redirect(socket, to: "/")
      def fallback(socket, _error), do: put_flash(socket, :error, "Something went wrong")
  """
  @callback fallback(Phoenix.LiveView.Socket.t(), any) :: Phoenix.LiveView.Socket.t()

  @doc """
  Injects the pipeline functions into the module that calls `use`.

  ## Options

    * `:live_view` (required) - module that implements this behaviour. Without
      it, compilation fails with `"Live view required"`.

  The module must have `assign/3` imported before the `use`, which
  `use Phoenix.LiveView` (or `use Phoenix.LiveComponent`) already does.

  ## Injected functions

  Below, "pipeline" is any of the three values of `t:pipeline/0`. The injected
  functions are public in your module.

  ### Protection

    * `ensure_authenticated(socket)` - returns the socket when
      `c:is_authenticated/1` is truthy; otherwise
      `{:error, socket, :unauthorized}`. Passes earlier errors on.
    * `ensure_not_authenticated(socket)` - the opposite: fails when there is an
      authenticated user. Useful on login and sign-up pages.

  Neither accepts `{:skip, socket}`.

  ### Steps

    * `step(pipeline, fun)` - calls `fun.(socket)` and returns the result.
    * `step(pipeline, :connected, fun)` - calls `fun` only when the socket is
      connected (WebSocket); on the initial HTTP render the socket goes straight
      through.
    * `step(pipeline, :disconnected, fun)` - calls `fun` only on the initial HTTP
      render, before the connection.
    * `assign_value(value, socket, key)` - the same as
      `assign(socket, key, value)`, with the value as the first argument.
      Accepts only a socket, not a pipeline tuple.

  In every form of `step`, `:skip` and `:error` are passed on without calling
  `fun`.

      socket
      |> step(fn socket ->
        if socket.assigns.users == [], do: {:skip, socket}, else: socket
      end)
      |> step(:connected, &subscribe/1)
      |> noreply()

  ### Output

    * `ok(pipeline)` - returns `{:ok, socket}`, for `mount/3`.
    * `noreply(pipeline)` - returns `{:noreply, socket}`, for `handle_event/3`,
      `handle_params/3`, and `handle_info/2`.
    * `resolve(pipeline)` - returns just the socket.
    * `resolve(pipeline, fun)` - calls `fun.(socket)` only when the socket is
      connected and returns the result **without** wrapping it in a tuple; when
      disconnected, returns the socket.

  In all four, an error goes through `c:fallback/2`; in `resolve/2`, `fun` is not
  called on error or `:skip`.
  """
  defmacro __using__(opts) do
    alias Skeleton.Phoenix.LiveView

    quote do
      @live_view unquote(opts[:live_view]) || raise("Live view required")

      # Ensure authenticated
      #
      # Fails with {:error, socket, :unauthorized} when there is no user.
      # There is no clause for {:skip, socket}.

      def ensure_authenticated({:error, socket, error}), do: {:error, socket, error}
      def ensure_authenticated(socket), do: LiveView.do_ensure_authenticated(@live_view, socket)

      # Ensure not authenticated
      #
      # The opposite of the above: fails when there is an authenticated user.

      def ensure_not_authenticated({:error, socket, error}), do: {:error, socket, error}

      def ensure_not_authenticated(socket),
        do: LiveView.do_ensure_not_authenticated(@live_view, socket)

      # Assign value
      #
      # The value comes first so a query result can be piped into it.
      # `assign/3` is the one imported in the module that called `use`.

      def assign_value(value, %Phoenix.LiveView.Socket{} = socket, key),
        do: assign(socket, key, value)

      # Step
      #
      # Only a "clean" socket reaches the callback; :error and :skip are passed on.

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
      # Output of mount/3. The fallback is applied here.

      def ok({:error, socket, error}), do: {:ok, @live_view.fallback(socket, error)}
      def ok({:skip, socket}), do: {:ok, socket}
      def ok(socket), do: {:ok, socket}

      # Noreply
      #
      # Output of handle_event/3, handle_params/3, and handle_info/2.

      def noreply({:error, socket, error}), do: {:noreply, @live_view.fallback(socket, error)}
      def noreply({:skip, socket}), do: {:noreply, socket}
      def noreply(socket), do: {:noreply, socket}

      # Resolve
      #
      # resolve/1 returns the socket without a tuple. resolve/2 also runs one last
      # step, only when the socket is connected.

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
  Implementation of `ensure_authenticated/1`.

  Returns the socket when `live_view.is_authenticated(socket)` is truthy;
  otherwise, `{:error, socket, :unauthorized}`.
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
  Implementation of `ensure_not_authenticated/1`.

  Returns `{:error, socket, :unauthorized}` when
  `live_view.is_authenticated(socket)` is truthy; otherwise, the socket.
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
  Builds the access-denied error of the pipeline.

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
  Implementation of `step/3`: calls `callback` depending on the connection state.

  With `:connected`, only when `Phoenix.LiveView.connected?/1` is true; with
  `:disconnected`, only when it is false. Otherwise it returns the socket.

      iex> socket = %Phoenix.LiveView.Socket{}
      iex> Skeleton.Phoenix.LiveView.step(:connected, socket, fn _ -> :executed end) == socket
      true
      iex> Skeleton.Phoenix.LiveView.step(:disconnected, socket, fn _ -> :executed end)
      :executed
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
  Implementation of `resolve/2`: calls `callback` only when the socket is
  connected; otherwise, returns the socket.

      iex> socket = %Phoenix.LiveView.Socket{}
      iex> Skeleton.Phoenix.LiveView.resolve(socket, fn _ -> :executed end) == socket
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
