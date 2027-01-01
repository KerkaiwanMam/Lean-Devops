# "server" จำลอง: เครื่อง Ubuntu ที่มี Docker และ SSH ใช้ฝึก deploy เท่านั้น
FROM docker:29-dind AS docker

FROM ubuntu:26.04
RUN apt-get update \
    && apt-get install --yes --no-install-recommends ca-certificates curl iptables openssh-server \
    && rm -rf /var/lib/apt/lists/* /etc/ssh/ssh_host_* \
    && mkdir -p /run/sshd \
    && groupadd docker \
    && useradd --create-home --shell /bin/bash --groups docker deploy \
    && install -d -o deploy -g deploy /opt/demo
COPY --from=docker /usr/local/bin/ /usr/local/bin/
COPY --from=docker /usr/local/libexec/docker/ /usr/local/libexec/docker/
COPY --chown=deploy:deploy compose.yaml deploy.sh smoke-test.sh /opt/demo/
COPY --from=lab ssh-entry.sh /usr/local/bin/ssh-entry
COPY --from=lab start.sh /usr/local/bin/start
ENTRYPOINT ["start"]
