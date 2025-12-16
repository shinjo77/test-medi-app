# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## Project Overview

MediAppsPlatform is a Phoenix 1.8 web application built with the Ash Framework for domain modeling and authentication. It uses PostgreSQL for data storage and Oban for background job processing.

## Common Commands

```bash
# Initial setup
mix setup

# Run development server
mix phx.server
iex -S mix phx.server

# Run all tests
mix test

# Run specific test file
mix test test/path/to/test.exs

# Run previously failed tests
mix test --failed

# Before committing (compile with warnings-as-errors, unlock unused deps, format, test)
mix precommit

# Database operations (uses Ash, not raw Ecto)
mix ash.setup        # Full Ash setup
mix ash.migrate      # Run migrations
mix ash.reset        # Reset database

# Read task docs before using
mix help task_name
```

## Architecture

### Stack
- **Phoenix 1.8** with LiveView 1.1
- **Ash Framework 3.0** for domain modeling, resources, and policies
- **AshAuthentication** for user auth (password, magic link, confirmations)
- **AshPostgres** for PostgreSQL data layer
- **Oban** for background jobs with ObanWeb dashboard
- **Tailwind CSS v4** (no tailwind.config.js, uses @import syntax in app.css)

### Directory Structure
- `lib/medi_apps_platform/` - Business logic, Ash domains and resources
- `lib/medi_apps_platform_web/` - Phoenix web layer (controllers, LiveViews, components)
- `lib/medi_apps_platform/accounts/` - Accounts domain with User and Token resources

### Ash Framework Patterns
Domains are registered in `config/config.exs` under `ash_domains`. Resources belong to domains:

```elixir
# Domain (lib/medi_apps_platform/accounts.ex)
defmodule MediAppsPlatform.Accounts do
  use Ash.Domain, otp_app: :medi_apps_platform
  resources do
    resource MediAppsPlatform.Accounts.User
  end
end

# Resource (lib/medi_apps_platform/accounts/user.ex)
defmodule MediAppsPlatform.Accounts.User do
  use Ash.Resource,
    domain: MediAppsPlatform.Accounts,
    data_layer: AshPostgres.DataLayer,
    extensions: [AshAuthentication]
end
```

### LiveView Authentication
Use `on_mount` hooks in LiveViews for auth:
- `:live_user_required` - authenticated user must be present
- `:live_user_optional` - user may be present
- `:live_no_user` - user must NOT be present

### Tool Versions
Managed via asdf (see `.tool-versions`):
- Erlang 28.2
- Elixir 1.19.4
- Node.js 24.11.1

## Elixir Guidelines

### Variable Binding
Elixir variables are immutable but can be rebound. For block expressions (`if`, `case`, `cond`), you must bind the result:

```elixir
# INVALID: rebinding inside the `if` has no effect
if connected?(socket) do
  socket = assign(socket, :val, val)
end

# VALID: bind the result of the `if`
socket =
  if connected?(socket) do
    assign(socket, :val, val)
  end
```

### List Access
Lists do not support index-based access syntax. Use `Enum.at/2`:

```elixir
# INVALID
mylist[0]

# VALID
Enum.at(mylist, 0)
```

### Struct Access
Never use map access syntax on structs (`changeset[:field]`). Use dot notation (`my_struct.field`) or APIs like `Ecto.Changeset.get_field/2`.

### Other Rules
- Never nest multiple modules in the same file (causes cyclic dependencies)
- Don't use `String.to_atom/1` on user input (memory leak risk)
- Predicate functions end with `?` (e.g., `valid?` not `is_valid`). Reserve `is_` prefix for guards
- Use stdlib `Time`, `Date`, `DateTime`, `Calendar` for date/time - avoid extra deps
- OTP primitives require names: `{DynamicSupervisor, name: MyApp.MySup}`
- Use `Task.async_stream/3` with `timeout: :infinity` for concurrent enumeration
- Use `Req` for HTTP requests (already included), avoid HTTPoison/Tesla
- Avoid `mix deps.clean --all` unless truly necessary

## Phoenix Guidelines

### Router Scopes
Router `scope` blocks include an optional alias prefixed for all routes:

```elixir
scope "/admin", MediAppsPlatformWeb.Admin do
  pipe_through :browser
  live "/users", UserLive, :index  # Points to MediAppsPlatformWeb.Admin.UserLive
end
```

Don't create your own aliases for route definitions - the scope provides it.

### Phoenix 1.8 Specifics
- LiveView templates must begin with `<Layouts.app flash={@flash} ...>` wrapping all content
- `Layouts` is already aliased in `medi_apps_platform_web.ex`
- `<.flash_group>` is forbidden outside `layouts.ex`
- Use `<.icon name="hero-x-mark">` for icons, never Heroicons modules
- Use `<.input>` component for form inputs (if you override classes, no defaults are inherited)
- `Phoenix.View` is deprecated - don't use it
- Fix `current_scope` errors by moving routes to proper `live_session` and passing `current_scope` to `<Layouts.app>`

## HEEx Template Guidelines

### Syntax Rules
- Always use `~H` sigil or `.html.heex` files, never `~E`
- Use `{...}` for attribute interpolation and simple value interpolation in tag bodies
- Use `<%= ... %>` for block constructs (if, cond, case, for) in tag bodies
- HEEx comments: `<%!-- comment --%>`

```heex
<%!-- VALID --%>
<div id={@id}>
  {@my_assign}
  <%= if @condition do %>
    {@other_assign}
  <% end %>
</div>

<%!-- INVALID - will cause syntax errors --%>
<div id="<%= @id %>">
  {if @condition do}
  {end}
</div>
```

### No else-if
Elixir has no `else if` or `elsif`. Use `cond` or `case`:

```heex
<%= cond do %>
  <% condition1 -> %>
    ...
  <% condition2 -> %>
    ...
  <% true -> %>
    ...
<% end %>
```

### Class Lists
Must use `[...]` syntax for multiple/conditional classes:

```heex
<a class={[
  "px-2 text-white",
  @some_flag && "py-5",
  if(@other_condition, do: "border-red-500", else: "border-blue-100")
]}>Text</a>
```

### Other Rules
- Always use `<%= for item <- @collection do %>`, never `<% Enum.each %>`
- Add unique DOM IDs to key elements for testing: `<.form for={@form} id="product-form">`
- Use `Phoenix.Component.form/1` and `to_form/2`, never `Phoenix.HTML.form_for`
- For literal curlies in code blocks, use `phx-no-curly-interpolation`:

```heex
<code phx-no-curly-interpolation>
  let obj = {key: "val"}
</code>
```

- App-wide imports go in `medi_apps_platform_web.ex`'s `html_helpers` block

## LiveView Guidelines

### Navigation
Never use deprecated `live_redirect`/`live_patch`. Use:
- Templates: `<.link navigate={href}>` and `<.link patch={href}>`
- LiveViews: `push_navigate/2` and `push_patch/2`

### Naming and Structure
- Name LiveViews with `Live` suffix: `MediAppsPlatformWeb.WeatherLive`
- Avoid LiveComponents unless you have a strong, specific need

### Streams
Always use streams for collections to avoid memory issues:

```elixir
stream(socket, :items, items)              # basic append
stream(socket, :items, items, reset: true) # filter/reset
stream(socket, :items, items, at: -1)      # prepend
stream_delete(socket, :items, item)        # delete
```

Template pattern:

```heex
<div id="items" phx-update="stream">
  <div :for={{id, item} <- @streams.items} id={id}>
    {item.name}
  </div>
</div>
```

Streams are not enumerable - to filter, refetch and re-stream with `reset: true`:

```elixir
def handle_event("filter", %{"filter" => filter}, socket) do
  items = list_items(filter)
  {:noreply, stream(socket, :items, items, reset: true)}
end
```

Empty states with Tailwind (only works if empty div is only sibling to stream):

```heex
<div id="tasks" phx-update="stream">
  <div class="hidden only:block">No tasks yet</div>
  <div :for={{id, task} <- @streams.tasks} id={id}>{task.name}</div>
</div>
```

When updating assigns that affect streamed content, re-stream the items:

```elixir
{:noreply,
 socket
 |> stream_insert(:messages, message)
 |> assign(:editing_message_id, message_id)}
```

Never use deprecated `phx-update="append"` or `phx-update="prepend"`.

### JavaScript Hooks

#### Colocated Hooks (inline in HEEx)
Never write raw `<script>` tags. Use colocated hooks with `.` prefix names:

```heex
<input type="text" id="phone" phx-hook=".PhoneNumber" />
<script :type={Phoenix.LiveView.ColocatedHook} name=".PhoneNumber">
  export default {
    mounted() {
      this.el.addEventListener("input", e => {
        let match = this.el.value.replace(/\D/g, "").match(/^(\d{3})(\d{3})(\d{4})$/)
        if(match) {
          this.el.value = `${match[1]}-${match[2]}-${match[3]}`
        }
      })
    }
  }
</script>
```

#### External Hooks
Place in `assets/js/` and pass to LiveSocket:

```javascript
const MyHook = {
  mounted() { ... }
}
let liveSocket = new LiveSocket("/live", Socket, {
  hooks: { MyHook }
});
```

#### Hook Rules
- Always provide unique DOM id with `phx-hook`
- When hook manages its own DOM, add `phx-update="ignore"`

#### Client-Server Events
Push events to client (always rebind socket):

```elixir
socket = push_event(socket, "my_event", %{data: "value"})
```

Handle in JS hook:

```javascript
mounted() {
  this.handleEvent("my_event", data => console.log(data));
}
```

Push from client with reply:

```javascript
this.pushEvent("my_event", {one: 1}, reply => console.log(reply));
```

Handle on server:

```elixir
def handle_event("my_event", %{"one" => 1}, socket) do
  {:reply, %{two: 2}, socket}
end
```

## Testing Guidelines

### Process Testing
- Always use `start_supervised!/1` to start processes (guarantees cleanup)
- Avoid `Process.sleep/1` - use `Process.monitor/1` and assert on DOWN:

```elixir
ref = Process.monitor(pid)
assert_receive {:DOWN, ^ref, :process, ^pid, :normal}
```

- To synchronize, use `:sys.get_state/1` instead of sleeping

### LiveView Testing
- Use `Phoenix.LiveViewTest` and `LazyHTML` for assertions
- Use `render_submit/2` and `render_change/2` for form tests
- Reference DOM IDs in tests: `assert has_element?(view, "#my-form")`
- Never test raw HTML - use `element/2`, `has_element?/2`
- Test outcomes, not implementation details
- Debug with LazyHTML:

```elixir
html = render(view)
document = LazyHTML.from_fragment(html)
matches = LazyHTML.filter(document, "your-selector")
IO.inspect(matches, label: "Matches")
```

## JS and CSS Guidelines

### Tailwind CSS v4
No `tailwind.config.js` needed. Uses import syntax in `app.css`:

```css
@import "tailwindcss" source(none);
@source "../css";
@source "../js";
@source "../../lib/medi_apps_platform_web";
```

### Rules
- Never use `@apply` in CSS
- Write custom Tailwind components instead of using daisyUI
- Only `app.js` and `app.css` bundles are supported - import vendor deps into these files
- Never write inline `<script>` tags in templates

## UI/UX Guidelines

- Implement subtle micro-interactions (hover effects, smooth transitions)
- Ensure clean typography, spacing, and layout balance
- Focus on delightful details: hover effects, loading states, page transitions
