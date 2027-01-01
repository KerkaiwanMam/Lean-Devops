FROM alpine:3
RUN mkdir /data && chown 10001 /data
USER 10001
VOLUME /data
CMD ["sh", "-c", "date >> /data/visits && cat /data/visits && exec sleep 300"]
