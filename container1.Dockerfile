FROM ubuntu:latest

# Install the SSH server and create the directory sshd needs at runtime
RUN apt-get update && \
    apt-get install -y openssh-server && \
    mkdir -p /var/run/sshd

# Set up root's authorized_keys using the public key generated on the host
# (see README: ssh-keygen -t ed25519 -f ssh_key -N "")
RUN mkdir -p /root/.ssh && chmod 700 /root/.ssh
COPY ssh_key.pub /root/.ssh/authorized_keys
RUN chmod 600 /root/.ssh/authorized_keys && chown -R root:root /root/.ssh

# Allow root to log in, but ONLY via key -- no password auth at all,
# so there's nothing left for PAM or chpasswd to get in the way of
RUN sed -i -E 's/^#?\s*PermitRootLogin.*/PermitRootLogin prohibit-password/' /etc/ssh/sshd_config && \
    sed -i -E 's/^#?\s*PasswordAuthentication.*/PasswordAuthentication no/' /etc/ssh/sshd_config && \
    sed -i -E 's/^#?\s*PubkeyAuthentication.*/PubkeyAuthentication yes/' /etc/ssh/sshd_config

EXPOSE 22

# Run sshd in the foreground so the container stays alive
CMD ["/usr/sbin/sshd", "-D"]
