Build a modern Flutter mobile application named "SmartKhaata" for shopkeepers to manage customer transactions (like a digital khaata book).

Core Requirements:

* The app should work on both Android and iOS.
* Use a clean, modern UI design (Material Design / Cupertino hybrid).
* Use icons, colors, and simple UX for easy daily use.

Project Setup:

* Use "khaata-book" as the backend project name.
* Use Supabase MCP server for backend automation (authentication, database, APIs).
* Enable Google Sign-In via Supabase authentication.
* Use Stitch MCP server with the "Splash Screen" project for generating and managing UI design.
* Integrate Google Drive API:

  * Store uploaded invoice images/files in Google Drive
  * Maintain structured folders per user
  * Backup all app data (notes/transactions) to Google Drive

Main Features:

1. Add New Entry:

* Form fields:

  * Customer Name
  * Phone Number
  * Address (City/Village)
  * Amount
  * Transaction Type (Advance / Debt)
  * Date & Time (auto + editable)
  * Upload Invoice (image or PDF → stored in Google Drive)
* Use:

  * Green color + icon for Advance
  * Red color + icon for Debt
* Save entry in Supabase database and sync file link from Google Drive

2. View Entries:

* Show all transactions in a list
* Display:

  * Customer name
  * Amount (color-coded)
  * Type (Advance/Debt)
  * Date
* Add filters:

  * By City/Village
  * By Date (today, week, custom)
  * By Customer
* Add search functionality

3. Customer Management:

* Group entries by customer
* Show total balance (advance vs debt)
* View full transaction history per customer

4. Notifications:

* Reminders for pending debts
* Daily summary notifications
* Use Supabase or local notification scheduling

5. Dashboard:

* Total money given (debt)
* Total money received (advance)
* Net balance
* Charts (weekly/monthly analytics)

6. Extra Useful Features:

* Export transactions as PDF
* Backup & Restore:

  * Full data backup to Google Drive (JSON/CSV format)
* Dark mode support
* Add/Edit/Delete entries
* Share transaction details via WhatsApp
* Offline-first support with sync when online

Technical Requirements:

* Use Flutter (latest stable version)
* Backend:

  * Supabase MCP (Auth + Database)
* Authentication:

  * Google Sign-In via Supabase
* Storage:

  * Google Drive API for invoices and backups
* State Management:

  * Provider / Riverpod
* Follow clean architecture:

  * models/
  * services/
  * screens/
  * widgets/

Design Requirements (via Stitch MCP - "Splash Screen" project):

* Generate UI using Stitch MCP design system
* Splash Screen:

  * Minimal design with app logo and name "SmartKhaata"
  * Smooth animation (fade/scale)
* Use:

  * Rounded cards (12–16 radius)
  * Soft shadows
  * Clean typography
* Color system:

  * Green → Advance
  * Red → Debt
  * Neutral backgrounds (light & dark mode)
* Icons for all actions (add, delete, filter, upload, customer)

Screens to Include:

* Splash Screen (from Stitch "Splash Screen" project)
* Login/Register (Google Sign-In)
* Dashboard
* Add Entry
* View Entries
* Customer Details
* Settings (backup, dark mode, logout)

Output:

* Provide complete Flutter project code
* Fully integrated with:

  * Supabase MCP backend
  * Google Drive API
  * Stitch MCP UI system
* Include models, services, and API integration
* Ensure app runs without errors

Goal:

* Build a real-world, scalable, and user-friendly digital khaata app
* Combine modern UI, cloud backend, and external storage (Google Drive)
* Focus on usability, performance, and automation
