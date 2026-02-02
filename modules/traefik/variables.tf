# =============================================================================
# TRAEFIK MODULE VARIABLES
# =============================================================================

variable "environment" {
  description = "Environment name (dev, staging, prod)"
  type        = string
  default     = "dev"
}

# =============================================================================
# TRAEFIK CONFIGURATION
# =============================================================================

variable "traefik_version" {
  description = "Traefik Docker image version"
  type        = string
  default     = "v3.0"
}

variable "config_dir" {
  description = "Directory for Traefik configuration files"
  type        = string
  default     = "/tmp/traefik"
}

variable "log_level" {
  description = "Traefik log level (DEBUG, INFO, WARN, ERROR)"
  type        = string
  default     = "INFO"
}

variable "access_log_enabled" {
  description = "Enable access logging"
  type        = bool
  default     = true
}

# =============================================================================
# NETWORK CONFIGURATION
# =============================================================================

variable "network_name" {
  description = "Existing Docker network name to use. If empty, creates new network."
  type        = string
  default     = ""
}

variable "traefik_subnet" {
  description = "Subnet for Traefik network (if creating new)"
  type        = string
  default     = "172.20.0.0/24"
}

variable "traefik_ip" {
  description = "Static IP for Traefik container. If empty, uses DHCP."
  type        = string
  default     = ""
}

variable "user_networks" {
  description = "List of user network names to connect Traefik to"
  type        = list(string)
  default     = []
}

variable "bind_ip" {
  description = "IP address to bind ports to"
  type        = string
  default     = "0.0.0.0"
}

# =============================================================================
# PORT CONFIGURATION
# =============================================================================

variable "http_port" {
  description = "External HTTP port"
  type        = number
  default     = 80
}

variable "https_port" {
  description = "External HTTPS port"
  type        = number
  default     = 443
}

variable "dashboard_port" {
  description = "External dashboard port"
  type        = number
  default     = 8080
}

# =============================================================================
# HTTPS / SSL CONFIGURATION
# =============================================================================

variable "enable_https" {
  description = "Enable HTTPS entrypoint"
  type        = bool
  default     = false
}

variable "acme_email" {
  description = "Email for Let's Encrypt registration"
  type        = string
  default     = ""
}

# =============================================================================
# DASHBOARD CONFIGURATION
# =============================================================================

variable "dashboard_enabled" {
  description = "Enable Traefik dashboard"
  type        = bool
  default     = true
}

variable "dashboard_insecure" {
  description = "Allow insecure dashboard access (no TLS)"
  type        = bool
  default     = true
}

variable "dashboard_host" {
  description = "Hostname for dashboard access"
  type        = string
  default     = "traefik.localhost"
}

variable "dashboard_auth_enabled" {
  description = "Enable basic auth for dashboard"
  type        = bool
  default     = false
}

variable "dashboard_users" {
  description = "Basic auth users for dashboard (htpasswd format)"
  type        = list(string)
  default     = []
  # Example: ["admin:$apr1$H6uskkkW$IgXLP6ewTrSuBkTrqE8wj/"]
}

# =============================================================================
# DOCKER PROVIDER CONFIGURATION
# =============================================================================

variable "enable_docker_provider" {
  description = "Enable Docker provider for automatic service discovery"
  type        = bool
  default     = true
}

# =============================================================================
# SECURITY CONFIGURATION
# =============================================================================

variable "rate_limit_average" {
  description = "Average rate limit (requests/second)"
  type        = number
  default     = 100
}

variable "rate_limit_burst" {
  description = "Rate limit burst"
  type        = number
  default     = 50
}

variable "cors_allowed_origins" {
  description = "Allowed origins for CORS"
  type        = list(string)
  default     = ["*"]
}
