FROM alpine:3
RUN --mount=type=secret,id=api_token,required=true \
    echo "ดาวน์โหลดด้วย token" && test -s /run/secrets/api_token
CMD ["echo", "ok"]
