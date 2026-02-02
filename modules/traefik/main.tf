# =============================================================================
# TRAEFIK MODULE - GLOBAL REVERSE PROXY FOR LAB INFRASTRUCTURE
# =============================================================================
#
# This module deploys a Traefik reverse proxy that:
# - Routes HTTP/HTTPS traffic to tenant services via subdomains
# - Provides automatic SSL termination (optional)
# - Exposes a dashboard for monitoring
# - Supports dynamic configuration via file provider
#

# Pull Traefik image
resource "docker_image" "traefik" {
  name         = "traefik:${var.traefik_version}"
  keep_locally = true
}

# Create network for Traefik if not using existing
resource "docker_network" "traefik" {
  count  = var.network_name == "" ? 1 : 0
  name   = "${var.environment}-traefik-network"
  driver = "bridge"

  ipam_config {
    subnet  = var.traefik_subnet
    gateway = cidrhost(var.traefik_subnet, 1)
  }
}

# Volume for dynamic configuration
resource "docker_volume" "traefik_config" {
  name = "${var.environment}-traefik-config"
}

# Volume for SSL certificates (Let's Encrypt)
resource "docker_volume" "traefik_certs" {
  name = "${var.environment}-traefik-certs"
}

# Static Traefik configuration
resource "local_file" "traefik_static_config" {
  filename = "${var.config_dir}/traefik.yml"
  content  = yamlencode({
    # Global settings
    global = {
      checkNewVersion    = false
      sendAnonymousUsage = false
    }

    # API and Dashboard
    api = {
      dashboard = var.dashboard_enabled
      insecure  = var.dashboard_insecure
    }

    # Entrypoints
    entryPoints = merge(
      {
        web = {
          address = ":80"
        }
      },
      var.enable_https ? {
        websecure = {
          address = ":443"
        }
      } : {},
      var.dashboard_enabled ? {
        traefik = {
          address = ":8080"
        }
      } : {}
    )

    # Providers
    providers = {
      docker = var.enable_docker_provider ? {
        endpoint         = "unix:///var/run/docker.sock"
        exposedByDefault = false
        network          = var.network_name != "" ? var.network_name : docker_network.traefik[0].name
        watch            = true
      } : null

      file = {
        directory = "/etc/traefik/dynamic"
        watch     = true
      }
    }

    # Logging
    log = {
      level  = var.log_level
      format = "json"
    }

    accessLog = var.access_log_enabled ? {
      format = "json"
      filters = {
        statusCodes = ["200-299", "400-499", "500-599"]
      }
    } : null

    # Let's Encrypt configuration (optional)
    certificatesResolvers = var.enable_https && var.acme_email != "" ? {
      letsencrypt = {
        acme = {
          email   = var.acme_email
          storage = "/certs/acme.json"
          httpChallenge = {
            entryPoint = "web"
          }
        }
      }
    } : null
  })
}

# Dynamic configuration directory
resource "local_file" "traefik_dynamic_dir" {
  filename = "${var.config_dir}/dynamic/.gitkeep"
  content  = "# Dynamic Traefik configuration files go here\n"
}

# Default middleware configuration
resource "local_file" "traefik_middlewares" {
  filename = "${var.config_dir}/dynamic/middlewares.yml"
  content  = yamlencode({
    http = {
      middlewares = {
        # Rate limiting
        rate-limit = {
          rateLimit = {
            average = var.rate_limit_average
            burst   = var.rate_limit_burst
          }
        }

        # Security headers
        security-headers = {
          headers = {
            browserXssFilter        = true
            contentTypeNosniff      = true
            forceSTSHeader          = var.enable_https
            stsIncludeSubdomains    = var.enable_https
            stsPreload              = var.enable_https
            stsSeconds              = 31536000
            customFrameOptionsValue = "SAMEORIGIN"
          }
        }

        # CORS for API
        cors-api = {
          headers = {
            accessControlAllowMethods    = ["GET", "POST", "PUT", "DELETE", "OPTIONS"]
            accessControlAllowHeaders    = ["Content-Type", "Authorization"]
            accessControlAllowOriginList = var.cors_allowed_origins
            accessControlMaxAge          = 100
            addVaryHeader                = true
          }
        }

        # Basic authentication (for dashboard)
        auth-basic = {
          basicAuth = {
            users = var.dashboard_users
          }
        }

        # Compress responses
        compress = {
          compress = {}
        }
      }
    }
  })
}

# Dashboard router configuration
resource "local_file" "traefik_dashboard" {
  count    = var.dashboard_enabled ? 1 : 0
  filename = "${var.config_dir}/dynamic/dashboard.yml"
  content  = yamlencode({
    http = {
      routers = {
        dashboard = {
          rule        = "Host(`${var.dashboard_host}`)"
          service     = "api@internal"
          entryPoints = ["traefik"]
          middlewares = var.dashboard_auth_enabled ? ["auth-basic"] : []
        }
      }
    }
  })
}

# Traefik container
resource "docker_container" "traefik" {
  name    = "${var.environment}-traefik"
  image   = docker_image.traefik.image_id
  restart = "unless-stopped"

  # HTTP port
  ports {
    internal = 80
    external = var.http_port
    ip       = var.bind_ip
    protocol = "tcp"
  }

  # HTTPS port (optional)
  dynamic "ports" {
    for_each = var.enable_https ? [1] : []
    content {
      internal = 443
      external = var.https_port
      ip       = var.bind_ip
      protocol = "tcp"
    }
  }

  # Dashboard port
  dynamic "ports" {
    for_each = var.dashboard_enabled ? [1] : []
    content {
      internal = 8080
      external = var.dashboard_port
      ip       = var.bind_ip
      protocol = "tcp"
    }
  }

  # Docker socket for provider
  dynamic "volumes" {
    for_each = var.enable_docker_provider ? [1] : []
    content {
      host_path      = "/var/run/docker.sock"
      container_path = "/var/run/docker.sock"
      read_only      = true
    }
  }

  # Static configuration
  mounts {
    source    = var.config_dir
    target    = "/etc/traefik"
    type      = "bind"
    read_only = true
  }

  # Certificates volume
  mounts {
    source = docker_volume.traefik_certs.name
    target = "/certs"
    type   = "volume"
  }

  # Network
  networks_advanced {
    name         = var.network_name != "" ? var.network_name : docker_network.traefik[0].name
    ipv4_address = var.traefik_ip != "" ? var.traefik_ip : cidrhost(var.traefik_subnet, 2)
  }

  # Connect to user networks for routing
  dynamic "networks_advanced" {
    for_each = var.user_networks
    content {
      name = networks_advanced.value
    }
  }

  # Labels for self-discovery
  labels {
    label = "traefik.enable"
    value = "false"
  }

  labels {
    label = "environment"
    value = var.environment
  }

  labels {
    label = "service"
    value = "traefik"
  }

  # Health check
  healthcheck {
    test     = ["CMD", "traefik", "healthcheck"]
    interval = "10s"
    timeout  = "5s"
    retries  = 3
  }

  # Command
  command = [
    "--configFile=/etc/traefik/traefik.yml"
  ]

  depends_on = [
    local_file.traefik_static_config,
    local_file.traefik_middlewares
  ]
}
