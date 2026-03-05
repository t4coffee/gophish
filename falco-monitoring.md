# Falco Runtime Security for Gophish

## Overview

This setup provides comprehensive runtime security monitoring for Gophish using Falco, an open-source runtime security monitoring tool. Falco monitors system calls and kernel events to detect suspicious activities in real-time.

## Architecture

```
┌─────────────────┐    ┌─────────────────┐    ┌─────────────────┐
│   Gophish App   │    │  Falco Monitor  │    │ Falco Sidecar   │
│   (Container)   │◄──►│   (Host Level)  │◄──►│ (Container)     │
│   Port: 3333    │    │  System-wide    │    │  Gophish-specific│
│   Port: 80      │    │  Monitoring     │    │  Monitoring     │
└─────────────────┘    └─────────────────┘    └─────────────────┘
```

## Security Rules Implemented

### 1. Network Security
- **Suspicious Network Connections**: Detects unexpected outbound connections
- **Email Service Anomalies**: Monitors SMTP activities for unusual patterns

### 2. File System Security
- **Configuration File Protection**: Monitors config.json modifications
- **SSL Certificate Access**: Tracks unauthorized certificate access
- **Database Access Anomalies**: Detects unusual database operations

### 3. Process Security
- **Suspicious Process Execution**: Detects shells and interpreters
- **Privilege Escalation**: Monitors sudo, su, and setuid attempts
- **Web Shell Detection**: Identifies potential web shell installations

### 4. Container Security
- **Container Escape Attempts**: Detects chroot, mount, namespace manipulation
- **File System Anomalies**: Monitors unusual file operations

## Deployment Options

### Option 1: Automated Deployment (Recommended)
```bash
./deploy-gophish-falco.sh
```

### Option 2: Manual Deployment
```bash
# 1. Generate certificates
openssl req -newkey rsa:2048 -nodes -keyout gophish_admin.key -x509 -days 365 -out gophish_admin.crt -subj "/C=US/ST=State/L=City/O=Organization/CN=localhost"

# 2. Deploy with Docker Compose
docker-compose up -d --build

# 3. Verify deployment
docker-compose ps
```

## Monitoring and Alerting

### Real-time Monitoring
```bash
# View all logs
docker-compose logs -f

# View only Falco alerts
docker-compose logs -f falco

# View Falco log file
tail -f falco/logs/falco.log
```

### Alert Types and Priorities

#### CRITICAL Alerts
- Container escape attempts
- Privilege escalation
- Configuration file modifications

#### HIGH Alerts
- Suspicious network connections
- SSL certificate access
- Web shell detection
- Unexpected process execution

#### MEDIUM Alerts
- Database access anomalies
- Email service anomalies
- File system anomalies

## Customization

### Adding Custom Rules
1. Edit `falco/gophish-rules.yaml`
2. Add new rule definitions
3. Restart Falco: `docker-compose restart falco`

### Modifying Configuration
1. Edit `falco/falco.yaml`
2. Adjust output formats, priorities, or notifications
3. Restart Falco: `docker-compose restart falco`

### Integration with External Systems

#### Slack Integration
```yaml
# Add to falco.yaml outputs section
- format: json
  webhook:
    enabled: true
    url: "https://hooks.slack.com/services/YOUR/SLACK/WEBHOOK"
```

#### Elasticsearch Integration
```yaml
# Add to falco.yaml outputs section
- format: json
  elasticsearch:
    enabled: true
    url: "http://elasticsearch:9200"
    index: "falco"
    type: "_doc"
```

## Troubleshooting

### Common Issues

#### 1. Falco Fails to Start
```bash
# Check kernel version
uname -r

# Install kernel headers (Ubuntu/Debian)
sudo apt-get install linux-headers-$(uname -r)

# Install kernel headers (CentOS/RHEL)
sudo yum install kernel-devel-$(uname -r)
```

#### 2. Permission Issues
```bash
# Ensure proper permissions
sudo chown -R $USER:$USER falco/logs/
sudo chmod 755 falco/logs/
```

#### 3. Container Network Issues
```bash
# Check network connectivity
docker network ls
docker network inspect gophish_gophish-net
```

### Debug Mode
```bash
# Run Falco in debug mode
docker-compose run --rm falco falco --debug
```

## Performance Considerations

### Resource Requirements
- **CPU**: 0.5-1 core for Falco monitoring
- **Memory**: 256-512MB for Falco
- **Disk**: 100MB+ for logs (depending on activity)

### Optimization Tips
1. **Filter Noise**: Adjust rule thresholds to reduce false positives
2. **Log Rotation**: Implement log rotation for Falco logs
3. **Rate Limiting**: Configure appropriate rate limits in falco.yaml

## Security Best Practices

### 1. Rule Management
- Regularly review and update rules
- Test new rules in staging first
- Document rule changes

### 2. Alert Management
- Set up proper alert escalation
- Create runbooks for common alerts
- Regularly tune alert thresholds

### 3. Log Management
- Implement centralized logging
- Set up log retention policies
- Monitor log storage usage

## Compliance

This setup helps with:
- **PCI DSS**: Runtime monitoring and anomaly detection
- **SOC 2**: Security monitoring and incident response
- **HIPAA**: Access monitoring and audit trails
- **GDPR**: Data access monitoring and breach detection

## Next Steps

1. **Baseline Establishment**: Run for a week to establish normal behavior
2. **Alert Tuning**: Adjust rules based on false positives
3. **Integration**: Connect to SIEM or alerting system
4. **Automation**: Create automated response playbooks
5. **Regular Updates**: Keep Falco and rules updated

## Support and Resources

- **Falco Documentation**: https://falco.org/docs/
- **Falco GitHub**: https://github.com/falcosecurity/falco
- **Gophish Documentation**: https://getgophish.com/documentation/
- **Community Slack**: https://kubernetes.slack.com/archives/C91L68S5P
