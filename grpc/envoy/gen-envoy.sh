#!/bin/bash
# Generates an Envoy config: one gRPC-Web (HTTP/1.1) listener per gRPC server. 4760X -> 127.0.0.1:4750X (HTTP/2, h2c)
echo "static_resources:"; echo "  listeners:"
for i in 1 2 3 4 5 6; do cat <<L
  - name: grpcweb_$i
    address: { socket_address: { address: 127.0.0.1, port_value: 4760$i } }
    filter_chains:
    - filters:
      - name: envoy.filters.network.http_connection_manager
        typed_config:
          "@type": type.googleapis.com/envoy.extensions.filters.network.http_connection_manager.v3.HttpConnectionManager
          stat_prefix: grpcweb_$i
          codec_type: HTTP1
          route_config:
            virtual_hosts:
            - name: all
              domains: ["*"]
              routes:
              - match: { prefix: "/" }
                route: { cluster: grpc_$i, timeout: 0s }
          http_filters:
          - name: envoy.filters.http.grpc_web
            typed_config: { "@type": type.googleapis.com/envoy.extensions.filters.http.grpc_web.v3.GrpcWeb }
          - name: envoy.filters.http.router
            typed_config: { "@type": type.googleapis.com/envoy.extensions.filters.http.router.v3.Router }
L
done
echo "  clusters:"
for i in 1 2 3 4 5 6; do cat <<C
  - name: grpc_$i
    type: STATIC
    connect_timeout: 1s
    typed_extension_protocol_options:
      envoy.extensions.upstreams.http.v3.HttpProtocolOptions:
        "@type": type.googleapis.com/envoy.extensions.upstreams.http.v3.HttpProtocolOptions
        explicit_http_config: { http2_protocol_options: {} }
    load_assignment:
      cluster_name: grpc_$i
      endpoints: [ { lb_endpoints: [ { endpoint: { address: { socket_address: { address: 127.0.0.1, port_value: 4750$i } } } } ] } ]
C
done
