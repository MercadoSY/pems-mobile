// lib\models\app_user.dart
import 'package:cloud_firestore/cloud_firestore.dart';

class AppUser {
  final String id; // The user's primary identifier (email for admin, phone for worker)
  final String? name; // Worker's name, can be null for admin
  final bool isAdmin; // Differentiates between an Admin and a Worker
  final List<DocumentReference>? branches; // For workers, their assigned branches

  AppUser({
    required this.id,
    this.name,
    required this.isAdmin,
    this.branches,
  });
}