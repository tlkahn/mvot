# Simple Deployment: Rails + Existing Caddy (No systemd)

This guide shows how to run Rails manually and configure Caddy to proxy to it.

## Step 1: Deploy Rails Application

```bash
# SSH to your server
ssh ubuntu@your-server-ip

# Clone the repository
cd /var/www
sudo mkdir -p mvot
sudo chown ubuntu:ubuntu mvot
git clone <your-repo-url> mvot
cd mvot

# Install dependencies
bundle install --without development test

# Setup database
RAILS_ENV=production bin/rails db:prepare

# Precompile assets
RAILS_ENV=production bin/rails assets:precompile
```

## Step 2: Start Rails Server

```bash
cd /var/www/mvot

# Start Rails on port 3000 (default)
RAILS_ENV=production rails s

# Rails will now be running on localhost:3000
```

**Note:** This will run in the foreground. To run in background:

```bash
# Option A: Use nohup
nohup RAILS_ENV=production rails s > log/production.log 2>&1 &

# Option B: Use screen (if installed)
screen -S rails
RAILS_ENV=production rails s
# Press Ctrl+A then D to detach

# Option C: Use tmux (if installed)
tmux new -s rails
RAILS_ENV=production rails s
# Press Ctrl+B then D to detach
```

### Verify Rails is running:
```bash
curl http://localhost:3000
# Should return HTML from your Rails app
```

## Step 3: Update Caddy Configuration

### Backup current config:
```bash
cd ~/caddies
cp caddy-http.json caddy-http.json.backup
```

### Option A: Use the provided config file

Upload `caddy-with-rails.json` to your server:
```bash
# From your local machine:
scp caddy-with-rails.json ubuntu@your-server-ip:~/caddies/

# On the server:
cd ~/caddies
mv caddy-with-rails.json caddy-http.json
```

### Option B: Manually add Rails route

Edit your existing config:
```bash
nano ~/caddies/caddy-http.json
```

Make these changes:

1. **Add `:443` to the listen array:**
```json
"listen": [
        ":80",
        ":443"
],
```

2. **Add Rails route BEFORE your existing file server route:**

Find the `"routes": [` section and add this route at the beginning:

```json
{
        "match": [
                {
                        "host": [
                                "haikusensei.com",
                                "www.haikusensei.com"
                        ]
                }
        ],
        "handle": [
                {
                        "handler": "subroute",
                        "routes": [
                                {
                                        "handle": [
                                                {
                                                        "handler": "reverse_proxy",
                                                        "headers": {
                                                                "request": {
                                                                        "set": {
                                                                                "X-Forwarded-For": ["{http.request.remote.host}"],
                                                                                "X-Forwarded-Host": ["{http.request.host}"],
                                                                                "X-Forwarded-Proto": ["{http.request.scheme}"],
                                                                                "X-Real-IP": ["{http.request.remote.host}"]
                                                                        }
                                                                }
                                                        },
                                                        "upstreams": [
                                                                {
                                                                        "dial": "localhost:3000"
                                                                }
                                                        ]
                                                }
                                        ]
                                }
                        ]
                }
        ],
        "terminal": true
},
```

3. **Add TLS automation section** (add this at the same level as "apps"):

```json
"tls": {
        "automation": {
                "policies": [
                        {
                                "subjects": [
                                        "haikusensei.com",
                                        "www.haikusensei.com"
                                ],
                                "issuers": [
                                        {
                                                "module": "acme"
                                        }
                                ]
                        }
                ]
        }
}
```

## Step 4: Reload Caddy

### Validate the config:
```bash
cd ~/caddies
sudo caddy validate --config caddy-http.json
```

### Reload using Caddy API:
```bash
curl -X POST http://localhost:2019/load \
  -H "Content-Type: application/json" \
  -d @caddy-http.json
```

### Or restart Caddy service:
```bash
sudo systemctl restart caddy
```

## Step 5: Test

```bash
# Test from server
curl -I https://haikusensei.com

# Or visit in browser
# https://haikusensei.com
```

## Managing the Rails Server

### Check if Rails is running:
```bash
ps aux | grep rails
# or
lsof -i :3000
```

### Stop Rails:
```bash
# Find the process ID
ps aux | grep rails

# Kill it
kill <PID>

# Or if using screen/tmux, reattach and Ctrl+C
screen -r rails
# Press Ctrl+C
```

### Restart Rails:
```bash
# Stop existing process first
pkill -f "rails s"

# Start again
cd /var/www/mvot
nohup RAILS_ENV=production rails s > log/production.log 2>&1 &
```

### View Rails logs:
```bash
tail -f /var/www/mvot/log/production.log
```

## Complete Example JSON Config

Here's what your final `caddy-http.json` should look like:

```json
{
        "apps": {
                "http": {
                        "servers": {
                                "srv0": {
                                        "listen": [
                                                ":80",
                                                ":443"
                                        ],
                                        "routes": [
                                                {
                                                        "match": [
                                                                {
                                                                        "host": [
                                                                                "haikusensei.com",
                                                                                "www.haikusensei.com"
                                                                        ]
                                                                }
                                                        ],
                                                        "handle": [
                                                                {
                                                                        "handler": "subroute",
                                                                        "routes": [
                                                                                {
                                                                                        "handle": [
                                                                                                {
                                                                                                        "handler": "reverse_proxy",
                                                                                                        "headers": {
                                                                                                                "request": {
                                                                                                                        "set": {
                                                                                                                                "X-Forwarded-For": ["{http.request.remote.host}"],
                                                                                                                                "X-Forwarded-Host": ["{http.request.host}"],
                                                                                                                                "X-Forwarded-Proto": ["{http.request.scheme}"],
                                                                                                                                "X-Real-IP": ["{http.request.remote.host}"]
                                                                                                                        }
                                                                                                                }
                                                                                                        },
                                                                                                        "upstreams": [
                                                                                                                {
                                                                                                                        "dial": "localhost:3000"
                                                                                                                }
                                                                                                        ]
                                                                                                }
                                                                                        ]
                                                                                }
                                                                        ]
                                                                }
                                                        ],
                                                        "terminal": true
                                                },
                                                {
                                                        "handle": [
                                                                {
                                                                        "handler": "vars",
                                                                        "root": "/var/www/site"
                                                                },
                                                                {
                                                                        "encodings": {
                                                                                "gzip": {},
                                                                                "zstd": {}
                                                                        },
                                                                        "handler": "encode",
                                                                        "prefer": [
                                                                                "gzip",
                                                                                "zstd"
                                                                        ]
                                                                },
                                                                {
                                                                        "browse": {},
                                                                        "handler": "file_server",
                                                                        "hide": [
                                                                                "./Caddyfile.old"
                                                                        ]
                                                                }
                                                        ]
                                                }
                                        ]
                                }
                        }
                },
                "tls": {
                        "automation": {
                                "policies": [
                                        {
                                                "subjects": [
                                                        "haikusensei.com",
                                                        "www.haikusensei.com"
                                                ],
                                                "issuers": [
                                                        {
                                                                "module": "acme"
                                                        }
                                                ]
                                        }
                                ]
                        }
                }
        }
}
```

## Troubleshooting

### Rails not accessible on port 3000:
```bash
# Check if Rails is running
ps aux | grep rails

# Check what's on port 3000
lsof -i :3000

# Start Rails if not running
cd /var/www/mvot
RAILS_ENV=production rails s
```

### Caddy not getting SSL certificate:
```bash
# Check DNS points to your server
dig haikusensei.com

# Check ports 80 and 443 are open
sudo ufw status
sudo ufw allow 80
sudo ufw allow 443

# Check Caddy logs
sudo journalctl -u caddy -f
```

### 502 Bad Gateway:
```bash
# Rails is not running or not on port 3000
curl http://localhost:3000

# If curl fails, restart Rails
cd /var/www/mvot
nohup RAILS_ENV=production rails s > log/production.log 2>&1 &
```

## Important Notes

1. **The URL is `https://haikusensei.com`** - No port number needed! Port 3000 is only internal.

2. **Rails must be running** for the site to work. If you log out of SSH, use `nohup`, `screen`, or `tmux` to keep it running.

3. **For production use**, consider using systemd service (see DEPLOYMENT-EXISTING-CADDY.md) so Rails restarts automatically if the server reboots.

4. **DNS must be configured** - `haikusensei.com` A record must point to your server's IP address before Caddy can obtain SSL certificates.
