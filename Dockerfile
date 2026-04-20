FROM ubuntu:16.04

ENV DEBIAN_FRONTEND=noninteractive

COPY install.sh /root/install.sh
RUN chmod +x /root/install.sh

RUN bash /root/install.sh

COPY start.sh /root/start.sh
RUN chmod +x /root/start.sh

EXPOSE 80 88

CMD ["/root/start.sh"]
