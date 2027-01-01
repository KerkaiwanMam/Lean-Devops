# เครื่องฝึกที่มี SSH และ systemd เหมือน server จริง ใช้ฝึกเท่านั้น
FROM ubuntu:24.04
RUN apt-get update \
  && apt-get install --yes --no-install-recommends systemd systemd-sysv openssh-server python3 python3-apt sudo curl ca-certificates \
  && rm -rf /var/lib/apt/lists/* \
  && useradd --create-home --shell /bin/bash deploy \
  && echo 'deploy ALL=(ALL) NOPASSWD:ALL' > /etc/sudoers.d/deploy \
  && install --directory --owner deploy --group deploy --mode 700 /home/deploy/.ssh
CMD ["/sbin/init"]
