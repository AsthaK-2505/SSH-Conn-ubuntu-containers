# Project 1 — Two Docker Containers Talking Over SSH

This project demonstrates SSH communication between two Ubuntu Docker containers using **Docker Compose, a custom Docker network, and SSH key-based authentication**.

* **`container1`** → SSH server
* **`container2`** → SSH client

From `container2`, the final connection is:

```bash
ssh root@container1
```

No IP address or password is required.

---

## Why This Project Exists

The project started with two Ubuntu containers configured manually.

That setup worked, but had two problems:

1. **The configuration was temporary** — SSH, packages, passwords, etc. had to be configured again if the container was removed.
2. **The connection used an IP address** — Docker can change container IPs when containers are recreated.

Dockerfiles and Docker Compose solved both problems.

* **Dockerfiles** make the container configuration reproducible.
* **Docker Compose** creates and manages both containers together.
* A custom Docker network (`ssh-net`) provides Docker's internal DNS, allowing containers to communicate using their names.

So instead of:

```bash
ssh root@172.17.0.2
```

we can use:

```bash
ssh root@container1
```

---

## Why SSH Keys Instead of Passwords?

During the initial setup, password authentication kept failing even though the SSH configuration appeared correct.

The Ubuntu image being used is minimized, which can cause unexpected issues with password/PAM-based authentication.

Instead of continuing to depend on password authentication, the project was changed to **SSH key-based authentication**.

The setup is:

```text
ssh_key       → private key → container2
ssh_key.pub   → public key  → container1
```

`container1` stores the public key in:

```text
/root/.ssh/authorized_keys
```

and password authentication is disabled.

This also follows the standard approach for automated SSH communication.

---

## Project Structure

```text
Project1/
├── container1.Dockerfile
├── container2.Dockerfile
├── docker-compose.yml
├── ssh_key
└── ssh_key.pub
```

| File                    | Purpose                                    |
| ----------------------- | ------------------------------------------ |
| `container1.Dockerfile` | Builds the SSH server                      |
| `container2.Dockerfile` | Builds the SSH client                      |
| `docker-compose.yml`    | Builds, runs, and networks both containers |
| `ssh_key`               | Private SSH key                            |
| `ssh_key.pub`           | Public SSH key                             |

> **Never commit `ssh_key` to Git.**

---

## How to Run

### 1. Go to the project

```bash
cd ~/devops/docker/Project1
```

### 2. Generate the SSH keypair

Only needed if the keys don't already exist:

```bash
ssh-keygen -t ed25519 -f ssh_key -N ""
```

### 3. Build and start the containers

```bash
docker compose up -d --build
```

### 4. Enter `container2`

```bash
docker compose exec container2 bash
```

### 5. SSH into `container1`

```bash
ssh root@container1
```

That's it.

---

## Useful Commands

Stop and remove the containers:

```bash
docker compose down
```

Rebuild without cache:

```bash
docker compose build --no-cache
docker compose up -d
```

Check container status:

```bash
docker compose ps
```

View SSH server logs:

```bash
docker compose logs container1
```

---

## Final Architecture

```text
             ssh-net
        ┌─────────────────┐
        │                 │
        │  container1     │
        │  SSH Server     │
        │       ▲         │
        │       │ SSH     │
        │       │         │
        │  container2     │
        │  SSH Client     │
        │                 │
        └─────────────────┘

        ssh root@container1
```

### What This Project Demonstrates

* Dockerfiles
* Docker Compose
* Custom Docker networks
* Docker internal DNS
* Container-to-container communication
* SSH server/client setup
* SSH key-based authentication
* Reproducible container configuration

#### Manual SSH setup worked but was temporary and IP-dependent → Dockerfiles made it reproducible → Docker Compose and a custom network enabled name-based communication → SSH keys replaced unreliable password authentication.
