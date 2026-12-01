MUSIQUE IA - projet Flutter

1) Dans un dossier de ton choix :
     flutter create musique_ia
2) Copie par-dessus (remplace) : lib/main.dart et pubspec.yaml de ce zip.
3) Ouvre android/app/src/main/AndroidManifest.xml et ajoute, juste AVANT la ligne <application ...> :
     <uses-permission android:name="android.permission.INTERNET"/>
   (sans ça l'APK release n'a pas internet)
4) Dans lib/main.dart, remplace supabaseUrl, supabaseAnonKey, payNumber, whatsappNumber.
5) flutter pub get
6) flutter build apk --release
   -> android/../build/app/outputs/flutter-apk/app-release.apk

SUPABASE (dans cet ordre) :
 - SQL Editor : coller sql/01_supabase_credits.sql
 - Authentication > Providers > Email : désactiver "Confirm email" (plus simple au début)
 - Colab : lancer worker_musique_ia.ipynb avec GPU

AJOUTER DES CREDITS après un paiement confirmé (SQL Editor) :
   select add_credits('ID-UTILISATEUR-UUID', 10);
   (l'UUID est dans Authentication > Users)
