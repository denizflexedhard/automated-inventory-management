🛠️ StokOptim: Auto Parts Catalog System

StokOptim is an end-to-end solution designed for small to medium-sized businesses—specifically in the automotive spare parts sector. It consists of a Flutter-based Admin Panel and a React-based Customer Catalog Website.

🚀 Project Features

📱 Mobile Admin Panel (Flutter)

Multi-Photo Support: Ability to upload and manage up to 10 photos per product.

Advanced Error Handling: User-friendly red error messages for duplicate product codes and price limit exceeding (Numeric Overflow).

Real-time Inventory Management: Instantly update product prices and stock quantities.

Smart Keyboard: Automatic numpad support for numeric fields (Price/Stock).

💻 Customer Catalog Website (React)

Modern Design: Fast and mobile-responsive interface built with Tailwind CSS.

Dynamic Search: Instant filtering by part name or stock code.

WhatsApp Integration: Buttons that allow customers to contact the business directly with product info.

Image Gallery: Advanced visual presentation with a gallery slider in product details.

🏗️ Technology Stack

Backend: Supabase (PostgreSQL + Storage).

Mobile: Flutter & Dart.

Web: React.js & Tailwind CSS.

Deployment: Vercel (Web).

⚙️ Setup and Configuration

1. Supabase Setup

To run the project, define the following Row Level Security (RLS) policies via the SQL Editor in your Supabase dashboard:

-- Table Permissions
CREATE POLICY "Enable All for Anon" ON public.urunler FOR ALL TO anon USING (true) WITH CHECK (true);

-- Storage (urun-resimleri) Permissions
CREATE POLICY "Storage All for Anon" ON storage.objects FOR ALL TO anon USING (bucket_id = 'urun-resimleri') WITH CHECK (bucket_id = 'urun-resimleri');


2. Mobile App (Flutter)

Update SUPABASE_URL and SUPABASE_ANON_KEY in lib/main.dart with your own project credentials.

Install dependencies: flutter pub get.

Run the app: flutter run.

3. Website (React)

Install project dependencies: npm install.

Add required libraries: npm install lucide-react @tailwindcss/postcss.

Start the application: npm run dev.

📦 Deployment

The website is deployed for free using Vercel.

Upload your project to GitHub.

Import the project via Vercel.

Don't forget to add your Vercel URL as the "Site URL" in the Supabase Authentication -> URL Configuration section.

Note: This project was developed by a MIS student using AI-assisted "vibe coding" principles. 🚗💨
