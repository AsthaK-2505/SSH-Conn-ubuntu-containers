# Project1 — Two Docker Containers Talking Over SSH

This README explains what this project does, what actually went wrong along the way,
and why we ended up building it the way we did. Read this whenever you forget the story.

---

## 1. What this project actually is

Two Ubuntu containers on the same custom Docker network:

- **container1** → runs an SSH **server** (sshd)
- **container2** → has an SSH **client**, and connects into container1 by name:
  `ssh root@container1`

That's the whole goal: prove two containers can talk to each other securely over SSH,
using container **names** instead of IP addresses (which change every time a container
is recreated).

---

## 2. What I did manually, first (before Dockerfiles existed)

I ran `docker run -it ubuntu` twice, by hand, and inside each container I typed commands
directly:

- container1: `apt-get install openssh-server`, then `passwd root`, then `service ssh start`
- container2: `apt-get install openssh-client`, then `ssh root@<container1's IP>`

**This worked.** But it had two real problems:

1. **Nothing was saved.** Every fix (installing packages, starting sshd, setting the
   password) lived only inside that one running container. If the container was removed,
   or even just restarted, I had to redo all of it by hand — `service ssh start` every
   single time.
2. **I was using a raw IP address** (`172.17.0.2`) to connect, which Docker assigns
   randomly on its default network. That IP can change any time a container is recreated,
   so the setup wasn't repeatable.

So: it worked, but it wasn't a "project" — it was a one-off manual session.

---

## 3. Why we introduced a Dockerfile

A **Dockerfile** is just a recipe: a list of steps Docker runs once, while *building* an
image, so that every container made from that image starts already fully set up —
no manual `apt-get install` or `passwd` needed ever again.

`container1.Dockerfile` bakes in:
- installing `openssh-server`
- setting up SSH access
- a `CMD` that tells the container "your job is to run sshd" — so it starts
  automatically every time the container starts, forever, with zero manual steps.

`container2.Dockerfile` bakes in:
- installing `openssh-client`
- staying alive (`sleep infinity`) so you can `exec` into it and use `ssh` from inside.

This is the fix for problem #1 above (nothing being saved).

---

## 4. Why we introduced docker-compose.yml

**docker-compose.yml** is the file that ties both containers together as one unit —
instead of typing long `docker build` / `docker run` commands twice, `docker compose up`
builds and starts both containers at once.

The important part it fixes: it puts both containers on a **custom network**
(`ssh-net`) instead of Docker's default network. On a custom network, Docker runs
its own internal DNS, so containers can find each other **by name**:

```
ssh root@container1
```

No more copy-pasting IP addresses that change every time. This is the fix for
problem #2 above.

---

## 5. What went wrong once we containerized it (the "Permission denied" saga)

Once SSH was baked into the Dockerfile, the connection worked (host key exchange
succeeded, network worked, DNS name resolution worked) — but the **password kept
getting rejected**, even though:

- `sshd_config` correctly had `PermitRootLogin yes` and `PasswordAuthentication yes`
- `/etc/shadow` had a completely valid password hash for root
- We even set `UsePAM no` to rule out PAM entirely

None of that fixed it. The real, most likely cause: **Ubuntu's official Docker image
is a "minimized" image** — it strips out parts of the system (you can see this in the
login banner: *"This system has been minimized..."*). This minimization can interfere
with how SSH password authentication works under the hood, even when every setting
looks textbook-correct. It's a known rough edge of using minimized cloud images for
this kind of password-based SSH setup.

We spent a long time debugging this exact chain (sshd_config → PAM → shadow file)
because each of those *looked* like they should be the problem, one at a time — but
none of them actually were, because the real issue was baked into the base image itself.

---

## 6. Why we switched to SSH key–based authentication (the actual fix)

Instead of continuing to fight the password/PAM issue, we removed passwords from the
picture entirely and switched to **key-based SSH authentication**:

- Generate one SSH keypair on the host: `ssh_key` (private) and `ssh_key.pub` (public)
- Bake the **public** key into container1, as an entry in `/root/.ssh/authorized_keys`
  → this tells sshd "anyone who proves they hold the matching private key may log in"
- Bake the **private** key into container2, at `/root/.ssh/id_ed25519`
  → this is what the `ssh` client automatically uses to prove its identity
- Turn password login off entirely in container1's sshd config
  (`PasswordAuthentication no`)

Why this actually fixed things, rather than just working around them:
- Key-based auth doesn't go through the same code path that was broken
  (no password check, no PAM prompt at all)
- It also happens to be **the correct, standard way** to do SSH between machines
  in real DevOps work — password-based root login is normally disabled outright
  in production for security reasons anyway

So this wasn't a workaround — it's the setup you'd actually want even if the
password issue had never happened.

---

## 7. How to run this project, end to end

```bash
cd ~/devops/docker/Project1

# One-time: generate the keypair (only needed once, or if you delete these files)
ssh-keygen -t ed25519 -f ssh_key -N ""

# Build and start both containers
docker compose up -d --build

# Connect from container2 into container1, no password needed
docker compose exec container2 bash
ssh root@container1
```

To tear everything down and start completely fresh:

```bash
docker compose down
```

To rebuild from scratch, ignoring any cached layers:

```bash
docker compose build --no-cache
docker compose up -d
```

---

## 8. File-by-file summary

| File | Purpose |
|---|---|
| `container1.Dockerfile` | Builds the SSH **server** container. Installs openssh-server, adds the public key to authorized_keys, disables password auth, runs sshd in the foreground. |
| `container2.Dockerfile` | Builds the SSH **client** container. Installs openssh-client, adds the private key, stays alive with `sleep infinity`. |
| `docker-compose.yml` | Builds both containers and puts them on a shared custom network (`ssh-net`) so they can reach each other by container name instead of IP. |
| `ssh_key` / `ssh_key.pub` | The keypair used for passwordless login. **Never commit `ssh_key` (the private one) to git.** |

---

## 9. One-line version of the whole story

> Manual setup worked but wasn't saved anywhere and used a changing IP address →
> we wrote a Dockerfile + docker-compose.yml to make it permanent and name-based →
> password login broke because of quirks in Ubuntu's minimized base image →
> we switched to SSH key-based login, which sidestepped the problem and is also
> the better practice anyway.
