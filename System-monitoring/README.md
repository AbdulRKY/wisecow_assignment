# System and Application Health Monitoring

## Project Overview

This project implements automated system and application health monitoring using Bash scripting. It monitors Linux system resources, checks application availability, and generates alerts when unhealthy conditions are detected.

## Problem Statement 2

The project implements two selected objectives:

- Objective 1: System Health Monitoring Script
- Objective 4: Application Health Checker

## Technologies Used

- Bash Scripting
- Linux (Ubuntu)
- cURL
- AWK
- Git and GitHub

## Objective 1: System Health Monitoring

The script monitors:

- CPU utilization
- Memory utilization
- Root filesystem disk utilization
- Total process count
- Top five CPU-consuming processes

### Configured Thresholds

| Resource | Threshold |
|---|---|
| CPU | 80% |
| Memory | 80% |
| Disk | 80% |
| Process Count | 300 |

When a resource exceeds its configured threshold, the script generates a CRITICAL alert and records the health report in a log file.

### Execution

```bash
chmod +x system_health.sh
./system_health.sh
```

### Log File

```bash
cat system_health.log
```

## Objective 4: Application Health Checker

The script monitors the availability of the Wisecow application using HTTP status codes.

### Features

- HTTP status code monitoring
- Application UP and DOWN detection
- Request timeout handling
- Alert generation
- Health report logging
- Exit status reporting

### Application Configuration

- Application: Wisecow
- URL: https://localhost:4499
- Timeout: 10 seconds

### Execution

```bash
chmod +x application_health.sh
./application_health.sh
```

### Log File

```bash
cat application_health.log
```

### Exit Codes

| Exit Code | Description |
|---|---|
| 0 | Application is healthy |
| 1 | Application is unhealthy or unreachable |

## Project Structure

```text
system-monitoring/
├── system_health.sh
├── application_health.sh
├── .gitignore
└── README.md
```

## Security and Limitations

The application uses a local self-signed TLS certificate. Certificate verification is bypassed for local testing only and should remain enabled in production.

The scripts perform point-in-time health checks. Resource thresholds can be customized according to server capacity and workload.

## Conclusion

This project demonstrates practical Linux administration, Bash scripting, resource monitoring, application availability monitoring, alert generation, and logging.

## Author

Abdul Razak

DevOps and Cloud Computing