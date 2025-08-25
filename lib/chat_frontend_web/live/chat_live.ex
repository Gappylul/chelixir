defmodule ChatFrontendWeb.Live.ChatLive do
  use ChatFrontendWeb, :live_view

  @server_host ~C"127.0.0.1"
  @server_port 4040

  # Mount
  def mount(_params, _session, socket) do
    {:ok,
    assign(socket,
      messages: [],
      tcp_socket: nil,
      username: nil,
      username_submitted: false,
      last_sent_msg: "",
      skip_first_message: true
    )}
  end

  # Handle the username form
  def handle_event("set_username", %{"username" => username}, socket) do
    case :gen_tcp.connect(@server_host, @server_port, [:binary, active: true, packet: :line]) do
      {:ok, tcp_socket} ->
        :gen_tcp.send(tcp_socket, username <> "\n")
        {:noreply,
         assign(socket,
           tcp_socket: tcp_socket,
           username: username,
           username_submitted: true
         )}

      {:error, reason} ->
        {:noreply,
         update(socket, :messages, fn msgs -> msgs ++ ["Failed to connect: #{reason}"] end)}
    end
  end

  # Handle chat messages
  def handle_event("send", %{"msg" => msg}, socket) do
    if socket.assigns.username_submitted and socket.assigns.tcp_socket do
      :gen_tcp.send(socket.assigns.tcp_socket, msg <> "\n")
    end

    # Clear input box
    {:noreply, assign(socket, last_sent_msg: "")}
  end

  # Handle incoming TCP messages
  @spec handle_info(any(), any()) :: {:noreply, any()}
  def handle_info({:tcp, _port, data}, socket) do
    data = String.trim(data)

    if socket.assigns.skip_first_message do
      # Skip the first message and unset the flag
      {:noreply, assign(socket, skip_first_message: false)}
    else
      {:noreply, update(socket, :messages, fn msgs -> msgs ++ [data] end)}
    end
  end

  def handle_info({:tcp_closed, _port}, socket) do
    {:noreply, update(socket, :messages, fn msgs -> msgs ++ ["Disconnected from server"] end)}
  end

  def handle_info(_msg, socket), do: {:noreply, socket}

  # Render
  def render(assigns) do
    ~H"""
    <div class="p-4 max-w-lg mx-auto">
      <h1 class="text-xl font-bold mb-2">TCP Chat Room</h1>

      <%= if !@username_submitted do %>
        <form phx-submit="set_username" phx-reset="true" class="flex space-x-2">
          <input type="text" name="username" placeholder="Enter username" class="flex-grow border rounded px-2" />
          <button class="px-4 py-1 bg-blue-600 text-white rounded">Join</button>
        </form>
      <% else %>
        <ul class="border p-2 h-64 overflow-y-auto mb-2">
          <%= for msg <- @messages do %>
            <li><%= msg %></li>
          <% end %>
        </ul>

        <form phx-submit="send" phx-reset="true" class="flex space-x-2">
          <input
            type="text"
            name="msg"
            value={@last_sent_msg}
            placeholder="Message..."
            class="flex-grow border rounded px-2"
          />
          <button class="px-4 py-1 bg-blue-600 text-white rounded">Send</button>
        </form>
      <% end %>
    </div>
    """
  end
end
