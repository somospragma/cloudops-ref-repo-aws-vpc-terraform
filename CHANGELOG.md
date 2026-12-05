# Changelog

Todos los cambios notables en este proyecto serán documentados en este archivo.

El formato está basado en [Keep a Changelog](https://keepachangelog.com/en/1.0.0/),
y este proyecto adhiere a [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [1.2.0] - 2026-12-04

### 🚀 Añadido
- **Flow log opcional**: nueva variable `create_flow_log` (`bool`, default `true`, `nullable = false`). Con `false` no se crean el flow log ni
  sus cuatro recursos asociados (rol IAM, policy, attachment y log group)
- `flow_log_retention_in_days` ahora tiene default `null`: sigue siendo obligatorio cuando `create_flow_log = true` (precondition) y se rechaza
  con `create_flow_log = false`. Quien hoy pasa un valor no ve ningún cambio

### 🔧 Cambiado
- Los recursos del flow log (`aws_iam_role.vpc_flow_logs_role`, `aws_iam_policy.vpc_flow_logs_policy`,
  `aws_iam_role_policy_attachment.vpc_flow_logs_role_policy_attachment`, `aws_cloudwatch_log_group.vpc_flow_log_group`,
  `aws_flow_log.vpc_flow_log`) tienen `count`; nuevo `moved.tf` los traslada de `<recurso>` a `<recurso>[0]`

### 🧪 Tests
- Nuevos `tests/` con `terraform test` y `mock_provider` (sin AWS): compatibilidad, `create_flow_log` y migración de state con fixture

### 🔄 Compatibilidad
- Con los valores por defecto: mismos recursos, mismos nombres físicos y mismos atributos que en 1.0.4
- Las direcciones cambian de `<recurso>` a `<recurso>[0]`; los `moved` las trasladan (Terraform también lo hace de forma implícita al agregar `count`).
  Probado con el provider mockeado; no contra AWS
- ⚠️ `create_flow_log = false` sobre una VPC que ya tiene el flow log del módulo destruye el flow log, el rol y el log group (y sus logs)
- Sin cambios de `required_version` ni del provider mínimo

## [1.0.4] - 2026-05-27

### 🚀 Añadido
- **Rutas Custom en NAT Regional**: Nueva variable `nat_regional_custom_routes` para inyectar rutas en la route table del NAT Gateway regional (edge association)
  - Permite agregar rutas de retorno a spokes vía Transit Gateway
  - Solo aplica cuando `create_nat = true` y `nat_mode = "regional"`
  - Backward-compatible: default `[]` (sin cambios si no se usa)
  - Soporta todos los targets: `transit_gateway_id`, `nat_gateway_id`, `network_interface_id`, etc.

## [1.0.3] - 2024-12-29

### 📚 Documentación
- **IAM Permissions**: Agregada documentación completa de permisos IAM requeridos
  - Nuevo directorio `iam-permissions/` con README detallado
  - Política IAM mínima en formato JSON (`vpc-deployment-policy.json`)
  - Guía de troubleshooting y mejores prácticas
- **README**: Actualizado con sección de permisos IAM

### 🔧 Mejoras
- Sin cambios en funcionalidad del módulo
- Mejora en documentación para facilitar adopción

## [1.0.2] - 2025-12-17

### 🚀 Añadido
- **NAT Gateway Regional**: Soporte completo para el nuevo modo de NAT Gateway de AWS
  - Variable `nat_mode` para elegir entre 'zonal' (por defecto) o 'regional'
  - Variable `nat_regional_mode` para modo automático o manual de IPs
  - Variable `nat_regional_az_config` para configuración manual de EIPs por AZ
  - Outputs adicionales: `nat_gateway_id`, `nat_gateway_mode`, `regional_nat_gateway_route_table_id`
- **Sistema de Tags Adicionales**: Variable `additional_tags` para aplicar tags personalizados a todos los recursos
  - Sigue el mismo patrón del módulo EKS Cluster
  - Permite agregar tags específicos como los requeridos por EKS (`kubernetes.io/role/elb`, etc.)
- **Nomenclatura Centralizada**: Archivo `locals.tf` para gestión centralizada de nombres de recursos
  - Todos los nombres de recursos se generan en un solo lugar
  - Facilita mantenimiento y consistencia
- **Variable `aws_region`**: Nueva variable obligatoria para especificar la región de AWS
- **Variable `project`**: Reemplaza `functionality` para mejor claridad semántica

### 🔧 Cambiado
- **BREAKING CHANGE**: Refactorización completa de nomenclatura usando `locals.tf`
  - Todos los nombres de recursos ahora se generan de forma centralizada
  - Simplificación del código en `main.tf` usando referencias a `local.*`
- Recurso `aws_nat_gateway.nat` renombrado a `aws_nat_gateway.nat_zonal` para claridad
- Recurso `aws_eip.eip` ahora solo se crea en modo zonal
- Recurso `aws_route.nat_route` ahora soporta ambos modos (zonal y regional)
- Todos los recursos ahora soportan `additional_tags` mediante merge con tags base
- Sample actualizado a `vpc-regional/` con ejemplo completo de NAT Regional

### 🐛 Corregido
- **CRITICAL FIX**: Corregida duplicación de región en availability_zone en `locals.tf`
  - El módulo estaba concatenando `${var.aws_region}${subnet.availability_zone}` resultando en valores inválidos como `us-east-1us-east-1a`
  - Ahora se usa directamente `subnet.availability_zone` que debe contener la AZ completa (ej: "us-east-1a")

### 📚 Documentación
- README.md completamente actualizado con:
  - Ejemplos de NAT Gateway Regional (modo auto y manual)
  - Comparación detallada entre modo Zonal vs Regional
  - Todos los ejemplos corregidos con AZ completas
  - Estructura del módulo actualizada incluyendo `locals.tf`
  - Variable `project` en lugar de `functionality`
  - Tabla de variables actualizada con `aws_region` y `additional_tags`

### ✨ Características del NAT Gateway Regional
- **Simplicidad**: Un solo NAT Gateway para toda la VPC
- **Sin subnets públicas**: No requiere subnets públicas para el NAT
- **Alta disponibilidad automática**: Se expande automáticamente a nuevas AZs
- **Mayor capacidad**: Hasta 32 IPs por AZ (vs 8 en modo zonal)
- **Route table automática**: Crea automáticamente route table con ruta al IGW
- **Más económico**: Un solo NAT Gateway en lugar de uno por AZ

### 🔄 Compatibilidad
- **100% compatible con versiones anteriores**: Por defecto usa modo 'zonal'
- No se requieren cambios en configuraciones existentes para mantener comportamiento actual
- Para usar modo regional, simplemente agregar `nat_mode = "regional"`

### 📝 Notas de Migración
- **IMPORTANTE**: Ahora debes pasar la availability_zone completa en tu configuración:
  ```hcl
  # ✅ CORRECTO
  availability_zone = "us-east-1a"
  
  # ❌ INCORRECTO (ya no funciona)
  availability_zone = "a"
  ```
- Si usas `functionality`, cámbiala a `project`
- Agrega la variable `aws_region` a tu configuración

## [1.0.0] - 2024-10-18

### Añadido
- Lanzamiento inicial del módulo VPC.
- Creación de VPC con bloque CIDR configurable.
- Soporte para creación de subredes públicas y privadas.
- Configuración de Internet Gateway (IGW) opcional.
- Configuración de NAT Gateway opcional.
- Implementación de tablas de rutas para cada subred.
- Soporte para rutas personalizadas.
- Configuración del grupo de seguridad predeterminado de la VPC.
- Estructura del proyecto con carpetas `modules/vpc` y `sample`.
- README.md completo con descripción del módulo, estructura, inputs y outputs.
- Ejemplo de uso funcional en la carpeta `sample`.

### Cambiado
- N/A

### Eliminado
- N/A

### Corregido
- N/A

### Seguridad
- Configuración inicial de mínimos de seguridad.

## [1.0.1] - 2024-10-18

## [1.0.1] - 2025-01-13
### Update
- Zona de diponilibilidad.
### Añadido
- outputs Route Table - Subnet Id
