import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../models/service_model.dart';

class ServiceRepository {
  ServiceRepository._() {
    _init();
  }
  static final ServiceRepository instance = ServiceRepository._();

  final CollectionReference<Map<String, dynamic>> _servicesCollection =
      FirebaseFirestore.instance.collection('services');

  // نفس الـ ValueNotifier القديم: كل الشاشات بتستمع له وبتتحدث تلقائياً
  final ValueNotifier<List<ServiceModel>> services = ValueNotifier([]);

  StreamSubscription? _sub;

  void _init() {
    // الاستماع مربوط بحالة تسجيل الدخول: يبدأ بعد الدخول ويتوقف بعد الخروج،
    // وبيرجع يشتغل لما حدا يسجّل دخول من جديد
    FirebaseAuth.instance.authStateChanges().listen((user) async {
      await _sub?.cancel();
      _sub = null;

      if (user == null) {
        services.value = [];
        return;
      }

      // أول مرة: لو المجموعة فاضية نزرع بيانات تجريبية (وما ننهار لو فشلت القراءة)
      try {
        final snapshot = await _servicesCollection.limit(1).get();
        if (snapshot.docs.isEmpty) {
          await _seedInitialData();
        }
      } catch (e) {
        debugPrint('ServiceRepository seed check failed: $e');
      }

      _sub = _servicesCollection.snapshots().listen((snapshot) {
        final list = <ServiceModel>[];
        for (final doc in snapshot.docs) {
          try {
            list.add(ServiceModel.fromMap(doc.id, doc.data()));
          } catch (e) {
            // مستند تالف: منتخطاه بدل ما تنهار القائمة كلها
            debugPrint('Skipping bad service document ${doc.id}: $e');
          }
        }
        services.value = list;
      }, onError: (e) => debugPrint('ServiceRepository listen error: $e'));
    });
  }

  Future<void> _seedInitialData() async {
    final batch = FirebaseFirestore.instance.batch();
    final seedServices = [
      ServiceModel(
        id: '1',
        name: 'Al Shifa Medical Point',
        type: ServiceType.medical,
        status: ServiceStatus.working,
        latitude: 31.5017,
        longitude: 34.4668,
        address: 'Al-Shifa Street, Gaza',
      ),
      ServiceModel(
        id: '2',
        name: 'Water Station 1',
        type: ServiceType.water,
        status: ServiceStatus.working,
        latitude: 31.5030,
        longitude: 34.4650,
        address: 'Al-Nasr Street, Gaza',
      ),
      ServiceModel(
        id: '3',
        name: 'Community Kitchen',
        type: ServiceType.food,
        status: ServiceStatus.working,
        latitude: 31.4990,
        longitude: 34.4720,
        address: 'Omar Al-Mukhtar Street, Gaza',
      ),
    ];
    for (final s in seedServices) {
      batch.set(_servicesCollection.doc(s.id), s.toMap());
    }
    await batch.commit();
  }

  // إضافة خدمة جديدة: بنكتبها كمستند جديد على Firestore،
  // والقائمة بتتحدث تلقائياً بفضل الاستماع الحي فوق
  Future<void> addService(ServiceModel service) async {
    await _servicesCollection.doc(service.id).set(service.toMap());
  }

  // حذف خدمة: بنمسح المستند من Firestore بالاعتماد على الـ id
  Future<void> removeService(String id) async {
    await _servicesCollection.doc(id).delete();
  }
}
