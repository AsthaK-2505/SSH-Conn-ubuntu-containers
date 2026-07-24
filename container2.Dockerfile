FROM ubuntu:latest

# Install only the SSH client (no server needed on this side)
RUN apt-get update && \
    apt-get install -y openssh-client && \
    apt-get clean

# Set up the private key so `ssh root@container1` works with no password prompt
RUN mkdir -p /root/.ssh && chmod 700 /root/.ssh
COPY ssh_key /root/.ssh/id_ed25519
RUN chmod 600 /root/.ssh/id_ed25519 && chown -R root:root /root/.ssh

# Keep this container alive so you can exec into it
CMD ["sleep", "infinity"]
