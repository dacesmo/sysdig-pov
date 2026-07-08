# Minimal app just so we have something real to sign and admit.
FROM nginx:1.27-alpine
# Links the GHCR package to the repo so it shows under github.com/dacesmo/sysdig-pov/packages
LABEL org.opencontainers.image.source="https://github.com/dacesmo/sysdig-pov"
RUN echo "Sysdig PoV - signed image demo" > /usr/share/nginx/html/index.html
EXPOSE 80
