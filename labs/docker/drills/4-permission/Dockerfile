FROM alpine:3
USER 10001
VOLUME /data
CMD ["sh", "-c", "date >> /data/visits && cat /data/visits && exec sleep 300"]
