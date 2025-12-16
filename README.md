# MediAppsPlatform

To start your Phoenix server:

* Run `mix setup` to install and setup dependencies
* Start Phoenix endpoint with `mix phx.server` or inside IEx with `iex -S mix phx.server`

Now you can visit [`localhost:4000`](http://localhost:4000) from your browser.

Ready to run in production? Please [check our deployment guides](https://hexdocs.pm/phoenix/deployment.html).

## Connecting with Livebook

You can connect [Livebook](https://livebook.dev/) to your running development server for interactive debugging and exploration:

1. Start the Phoenix server with a named node:
   ```sh
   iex --name dev@127.0.0.1 --cookie secret -S mix phx.server
   ```

2. In Livebook, connect to the node:
   - Open **Runtime settings** (click the runtime icon in the sidebar)
   - Select **Configure**
   - Choose **Attached node**
   - Enter the node name: `dev@127.0.0.1`
   - Enter the cookie: `secret`
   - Click **Connect**

Once connected, you can interact with your running application, inspect processes, and execute code in the context of your Phoenix server.

## CI/CD and Deployment

This project uses GitHub Actions for continuous integration and automated deployments. See the [Workflows Documentation](.github/workflows/README.md) for detailed information about:

- CI/CD pipeline architecture
- Deployment workflows for dev, staging, and production environments
- Release management with release-please
- Environment protection and approval process
- How to create releases and deploy changes

**Quick Reference:**
- **CI Tests:** Run automatically on PRs and main branch pushes (unit tests, linting, formatting)
- **E2E Tests:** Run automatically on PRs and main branch pushes (Playwright tests)
- **Dev Deployment:** Automatic on merge to main (no additional tests)
- **Staging Deployment:** Automatic when release-please creates a `v*` tag (runs CI tests, merge release PR)
- **Production Deployment:** Scheduled daily at 2PM Sydney time (runs CI tests, requires approval)

For full details, see [.github/workflows/README.md](.github/workflows/README.md).

## Install Programming Languages

It is recommended to use [asdf](https://github.com/asdf-vm/asdf) to manage versions of Elixir, Erlang and Nodejs. You can install it with:

```sh
brew install asdf
```

To get more information about asdf, please refer to their official [Getting Started](https://asdf-vm.com/guide/getting-started.html) guide.

In order to manage versions of Erlang, Elixir and Nodejs, one first needs to add the plugins:

```sh
asdf plugin add elixir
asdf plugin add erlang
asdf plugin add nodejs
```

The latest versions of Erlang, Elixir and Nodejs for this repo are specified in `.tool-versions`. You can install them by running the following under the project root directory:

```sh
asdf install
```

## Managing Environment Variables

It is recommended to use [direnv](https://direnv.net/) to manage project specific environment variables. To install:

```sh
brew install direnv
```

But you still need to hook it into Zsh by adding the following in the `~/.zshrc` file:

```
eval "$(direnv hook zsh)"
```

If you use a different shell, please refer to <https://direnv.net/docs/hook.html> for hooking it into your shell.

After direnv is installed and setup, you can create a `.envrc` file in the project root directory with:

```sh
cp .envrc.example .envrc
```

Then fill in the values in the `.envrc` file.

```
export FEATURE_FLAGS_TOKEN=<your-token-for-local-dev-env>
```

Once that's done, next time you navigate to the project root directory in terminal, you should see a prompt like this:

```
direnv: error [path to project]/.envrc is blocked. Run `direnv allow` to approve its content
```

You can run `direnv allow` to approve. Then whenever you navigate to the directory again, it'll load the content of the `.envrc` file automatically in the current shell.

Further information about direnv can be found on its website: <https://direnv.net/>

## Feature Flags

This application uses [FunWithFlags](https://github.com/tompave/fun_with_flags) for feature flag management.

### Configuration

- **Persistence:** PostgreSQL (via Ecto)
- **Cache:** ETS with 15-minute TTL (default)
- **Multi-node sync:** Phoenix.PubSub for cache invalidation

### Usage

```elixir
# Check if a flag is enabled
FunWithFlags.enabled?(:new_feature)

# Or use the helper module
MediAppsPlatform.Features.enabled?(:new_feature)

# Enable/disable globally
FunWithFlags.enable(:new_feature)
FunWithFlags.disable(:new_feature)

# Percentage rollout (e.g., 25% of users)
FunWithFlags.enable(:gradual_rollout, for_percentage_of: {:actors, 0.25})
```

### Admin UI

The feature flags admin UI is available at `/admin/feature-flags`.

**Authentication:** Requires basic authentication using credentials from environment variables.

```bash
# Set the credentials
export FEATURE_FLAGS_USERNAME=admin
export FEATURE_FLAGS_PASSWORD=password

# Access the UI in your browser
# Navigate to: http://localhost:4000/admin/feature-flags
# Enter the username and password when prompted
```

### Environment Variables

| Variable | Required | Description |
|----------|----------|-------------|
| `FEATURE_FLAGS_USERNAME` | Yes | Username for feature flags admin UI |
| `FEATURE_FLAGS_PASSWORD` | Yes | Password for feature flags admin UI |
