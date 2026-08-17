# Troubleshooting

Every entry below maps to a specific `omg doctor` finding. Findings are quoted
verbatim so you can search this file for the line you saw.

---

## `macOS cannot be a GPUStack worker node`

Not a configuration problem — GPUStack v2 supports Linux workers only, and
this is stated outright in the
[installation docs](https://docs.gpustack.ai/latest/installation/installation.md).
Apple Silicon's unified memory does not change it; there is no macOS worker
build to run.

What your Mac *can* do is run the GPUStack **server**, which needs no GPU at
all:

```bash
omg doctor --role server
omg install server
```

Then add Linux GPU boxes as workers from the Clusters page.

---

## `Docker Desktop detected, but worker nodes do not support it`

Worker containers run `--privileged --network=host` and bind-mount the docker
socket. Docker Desktop runs the daemon inside its own VM, so host networking
and device passthrough do not behave the way the worker expects — it will
either fail to start or come up unable to see the GPUs.

Install Docker Engine directly instead:

```bash
curl -fsSL https://get.docker.com | sh
```

On WSL2, install Docker Engine *inside* the WSL distribution and disable the
Docker Desktop WSL integration for that distro.

---

## `NVIDIA driver <version> is too old`

GPUStack v2's container image is built against CUDA 12.8, which requires driver
`570.26` or newer on Linux. Older drivers will let the container start and then
fail when the backend initialises CUDA, which is a much more confusing failure
than this check.

```bash
nvidia-smi --query-gpu=driver_version --format=csv,noheader
```

Upgrade from your distribution's packages or
[nvidia.com/drivers](https://www.nvidia.com/en-us/drivers/). A reboot is
required. Note that the *driver* version is what matters here — you do not need
a matching CUDA toolkit installed on the host, since the toolkit ships inside
the container.

---

## `nvidia container toolkit is not configured`

The driver is fine; docker just cannot hand GPUs to containers. This is the
most commonly missed step, because `nvidia-smi` working on the host makes
everything look correct.

```bash
docker info | grep -i runtime          # should mention nvidia
```

If it does not:

```bash
# install the toolkit, then:
sudo nvidia-ctk runtime configure --runtime=docker
sudo systemctl restart docker
docker run --rm --runtime nvidia --gpus all ubuntu nvidia-smi
```

The same shape applies to the other vendors — AMD, Ascend, MThreads and
Iluvatar each ship their own container toolkit that must be registered with the
daemon and followed by a daemon restart.

---

## `ports already in use: ...`

GPUStack claims a wide set of ports. `5432` (its embedded PostgreSQL) and `80`
are the two that collide most often on a machine that has been used for
anything else.

```bash
ss -ltnp | grep -E ':(80|443|5432|10150|10161|30080)\b'
```

Only the UI port is freely remappable, via the docker `-p` flag:

```bash
omg install server --port 8080
```

The internal, gateway and worker ports are not currently configurable — free
them, or move the conflicting service. Run `omg ports` for the full inventory
with each port's purpose.

---

## `no NTP client found` / `clock is not synchronised`

GPUStack requires NTP so cluster nodes agree on time; skewed clocks show up
later as workers flapping between healthy and unreachable, which is a
genuinely unpleasant thing to debug from the symptom.

```bash
sudo apt install -y chrony        # or: systemd-timesyncd
sudo timedatectl set-ntp true
timedatectl status
```

---

## `neither Docker Hub nor quay.io is reachable`

The image cannot be pulled. If Docker Hub is slow or blocked but quay.io works,
GPUStack publishes a mirror and takes a flag to match:

```bash
sudo docker run -d --name gpustack \
    --restart unless-stopped \
    -p 80:80 \
    --volume gpustack-data:/var/lib/gpustack \
    quay.io/gpustack/gpustack \
    --system-default-container-registry quay.io
```

The trailing flag matters: without it the server will still try to pull
*backend* images from Docker Hub later, and the deployment will fail at model
start rather than at install.

For a fully disconnected network, see GPUStack's
[air-gapped installation guide](https://docs.gpustack.ai/latest/installation/air-gapped/).

---

## `Hugging Face unreachable; ModelScope reachable`

Expected on mainland-China networks and not a blocker. Deploy models by
choosing ModelScope as the source in the deploy dropdown rather than Hugging
Face, or mirror the weights and use a local-path deployment.

---

## `only N GiB free on /var/lib/docker`

Model weights are written to the docker data root, not to `$HOME`, so the disk
you were watching may not be the one filling up. A 32B model in BF16 is roughly
64 GiB, and GPUStack keeps backend images alongside it.

```bash
docker info --format '{{.DockerRootDir}}'
docker system df
```

Move the data root to a larger volume via `data-root` in
`/etc/docker/daemon.json`, then restart the daemon.

---

## Something else

- Container logs: `sudo docker logs -f gpustack`
- Initial admin password: `sudo docker exec gpustack cat /var/lib/gpustack/initial_admin_password`
- GPUStack's own [troubleshooting guide](https://docs.gpustack.ai/latest/troubleshooting/)
- GPUStack [Discord](https://discord.gg/VXYJzuaqwD)

If `omg doctor` passed and GPUStack still failed, that gap is worth an issue
here — a missing check is exactly the kind of bug this tool should have.
