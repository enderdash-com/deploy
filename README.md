# Enderdash deploy

Public deployment files for the Enderdash standalone agent.

Before you begin, copy the agent key from your Enderdash server setup page.
Replace `<agentKey>` in the examples with that value.

## Docker Compose

The Compose file mounts the Docker socket. Only use it on a host where the agent may manage Docker.

For a new install, download the Compose file into an empty directory. Keep the key in a private `.env` file. This example uses the [2.1.23 agent](https://github.com/enderdash-com/Enderdash/releases/tag/v2.1.23). Omit `ENDERDASH_AGENT_VERSION` to follow `latest`.

```bash
curl -fsSLO https://raw.githubusercontent.com/enderdash-com/deploy/main/agent/compose.yaml
umask 077
cat > .env <<'EOF'
ENDERDASH_AGENT_KEY=<agentKey>
ENDERDASH_AGENT_VERSION=2.1.23
EOF
```

Replace the placeholder before starting the agent. Check the image without printing the key.

```bash
docker compose config --images
docker compose up -d
docker compose ps
```

### Upgrade and roll back

Record the current image tag and back up the `enderdash-agent-data` volume before changing versions. Keep the same Compose directory and project name so the agent finds its existing data. The entrypoint creates the initial configuration only when the file is absent.

For example, to upgrade from 2.1.22, change `ENDERDASH_AGENT_VERSION` in `.env` to `2.1.23`. Check for an exported variable in your shell if the selected tag differs. Run these commands.

```bash
docker compose config --images
docker compose pull enderdash-agent
docker compose up -d enderdash-agent
docker compose ps
```

Confirm **Online** in Enderdash and verify fresh data from the intended host. To roll back, restore the previous tag in `.env` and repeat the same commands. Keep the data volume. For incompatible data changes, stop the agent and restore the matching backup before restarting.

The [Helm example](https://github.com/enderdash-com/helm-charts/blob/main/examples/agent.yaml) uses the same agent version.

## Podman Quadlet

To run the agent as a rootless Podman systemd user service, create the units and restrict access to the environment file.

```bash
mkdir -p ~/.config/containers/systemd
curl -fsSL https://raw.githubusercontent.com/enderdash-com/deploy/main/agent/quadlet/enderdash-agent.container \
  -o ~/.config/containers/systemd/enderdash-agent.container
curl -fsSL https://raw.githubusercontent.com/enderdash-com/deploy/main/agent/quadlet/enderdash-agent-data.volume \
  -o ~/.config/containers/systemd/enderdash-agent-data.volume

umask 077
cat > ~/.config/containers/systemd/enderdash-agent.env <<'EOF'
ENDERDASH_AGENT_KEY=<agentKey>
EOF
chmod 600 ~/.config/containers/systemd/enderdash-agent.env

systemctl --user enable --now podman.socket
systemctl --user daemon-reload
systemctl --user enable --now enderdash-agent.service
```

To check the service:

```bash
systemctl --user status enderdash-agent.service
```

## Kubernetes Kustomize

Create the namespace and Secret:

```bash
kubectl create namespace enderdash
kubectl -n enderdash create secret generic enderdash-agent \
  --from-literal=agentKey='<agentKey>'
```

Install the manifests:

```bash
kubectl apply -k 'https://github.com/enderdash-com/deploy//agent/kustomize/base?ref=main'
```

The default install grants Enderdash cluster-wide Kubernetes permissions so it
can manage workloads, exec sessions, port-forwards, debug containers, and YAML
apply or delete operations.

Install the read-only overlay instead when you want to restrict Enderdash to
inventory and log access. This includes cluster-wide read access to Secrets.

```bash
kubectl apply -k 'https://github.com/enderdash-com/deploy//agent/kustomize/readonly?ref=main'
```

To check the deployment:

```bash
kubectl -n enderdash get pods -l app.kubernetes.io/name=enderdash-agent
```

## Helm

See the [Helm guide](https://github.com/enderdash-com/helm-charts#choose-a-deployment) for supported installation paths, permissions and rollback. Use either Helm or Kustomize for an installation. Both manage resources with the same names.

## Contributing and support

Read [the contribution guide](CONTRIBUTING.md) for development and review.
Use [the support guide](SUPPORT.md) for questions and issue routing.
