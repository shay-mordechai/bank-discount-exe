ARG BASE_IMAGE=registry.bank-internal.local/base/python:3.12-slim@sha256:6b208e5a7f6d9e4d23c1a2a8f7b8e1c4a9f0e2d3b4c5a6d7e8f9a0b1c2d3e4f5
FROM ${BASE_IMAGE} AS builder

WORKDIR /build
ARG PIP_INSTALL_FLAGS="${PIP_INSTALL_FLAGS}"
COPY requirements.txt .
RUN pip install --no-cache-dir ${PIP_INSTALL_FLAGS} --prefix=/install -r requirements.txt

FROM ${BASE_IMAGE}

RUN groupadd --gid 10001 appgroup && \
    useradd --uid 10001 --gid appgroup --shell /usr/sbin/nologin --create-home appuser

WORKDIR /app
COPY --from=builder /install /usr/local
COPY main.py .

USER 10001:10001
EXPOSE 8080

CMD ["uvicorn", "main:app", "--host", "0.0.0.0", "--port", "8080", "--no-server-header"]
