FROM ubuntu:16.04

ENV DEBIAN_FRONTEND=noninteractive

COPY install.sh /root/install.sh
RUN chmod +x /root/install.sh

EXPOSE 80 88

CMD bash /root/install.sh && \
    service mysql start && \
    service memcached start && \
    service apache2 start && \
    nginx -g "daemon off;"
