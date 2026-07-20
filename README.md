# Advanced Statistics DataBase for Goalkeepers

A specialized relational database system designed for sports analytics and professional scouting. It tracks advanced statistics, subjective scout evaluations, biometric data, and financial market values specifically tailored for goalkeepers in the top 5 European leagues.

**Author:** Francesco Turchetto

---

## Core Features

* **Hybrid Data Ingestion:** Combines objective match statistics (PSxG, pass completion, high claims) with subjective qualitative scout reports (reflexes, positioning, distribution).
* **Career & Financial Tracking:** Maintains a historical log of player club affiliations and tracks the evolution of their market value over time.
* **Performance Optimization:** Implements deliberate denormalization (redundancy caching) to optimize heavy read operations common in analytical workloads, significantly reducing access costs.
* **Advanced Querying:** Utilizes Stored Procedures for complex data mining, such as identifying undervalued Under-23 prospects or filtering players based on specific physical and technical attributes.

---

## Database Architecture

The schema is heavily optimized for read-heavy analytical operations. For an in-depth mathematical analysis of our redundancy caching and normalization process, please refer to the [`docs/ARCHITECTURE.md`](docs/ARCHITECTURE.md) file.

### 1. Initial Conceptual E-R Schema
<p align="center">
  <img src="docs/conceptual_schema.png" alt="Conceptual E-R Schema" width="800">
</p>

### 2. Restructured E-R Schema (Post-Optimization & Generalization Removal)
<p align="center">
  <img src="docs/restructured_schema.png" alt="Restructured E-R Schema" width="800">
</p>

### 3. Logical Relational Schema
<p align="center">
  <img src="docs/logical_schema.png" alt="Logical Relational Schema" width="800">
</p>

---

## Setup & Initialization

The database is built using standard SQL (compatible with MySQL/MariaDB). To initialize the project, run the scripts located in the `sql/` directory in the following order:

1. `sql/01_schema.sql` - Creates the database, tables, constraints, and secondary B-TREE indexes.
2. `sql/02_procedures.sql` - Deploys the advanced analytical Stored Procedures.
3. `sql/03_triggers.sql` - Implements business logic triggers to ensure data integrity.