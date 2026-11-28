
job "vaultwarden-restore" {
  datacenters = ["dc1"]
  type        = "service"

  group "vaultwarden-restore" {
    count = 1

    network {
      port "http" {
        to = 80
      }
    }

    volume "vaultwarden-restore-final" {
      type      = "host"
      source    = "vaultwarden-restore-final"
      read_only = false
    }

    task "vaultwarden" {
      driver = "docker"

      config {
        image = "vaultwarden/server:latest"
        ports = ["http"]
      }

      env {
        DOMAIN              = "http://localhost"
        SIGNUPS_ALLOWED     = "false"
        INVITATIONS_ALLOWED = "false"
      }

      volume_mount {
        volume      = "vaultwarden-restore-final"
        destination = "/data"
        read_only   = false
      }

      resources {
        cpu    = 300
        memory = 256
      }
    }
  }
}
