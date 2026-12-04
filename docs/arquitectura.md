# CotizaPro — arquitectura inicial

Repositorio único modular. Flutter permanece en la raíz.

- `lib/app`: configuración, navegación y temas.
- `lib/features`: pantallas por funcionalidad.
- `lib/shared`: componentes comunes.
- Futuro `lib/engines`: cálculo comercial y técnico independiente de la interfaz.
- Futuro `backend/firebase`: reglas, índices y configuración de Firebase.
- Futuro `scripts/price_scraper`: bot Python.
- Futuro `scripts/excel_analysis`: inspección de la planilla.

La versión 0.1.0 es únicamente una interfaz base. No incluye persistencia, autenticación, catálogo real, cálculo, PDF ni sincronización. El tema y la selección de servicio se mantienen en memoria.
