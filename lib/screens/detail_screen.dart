import 'dart:io';
import 'package:flutter/material.dart';
import '../models/analysis_record.dart';
import 'analysis_screen.dart';
import '../services/storage_service.dart';

class DetailScreen extends StatelessWidget {
  final AnalysisRecord record;
  final StorageService? storageService;
  const DetailScreen({super.key, required this.record, this.storageService});
  @override
  Widget build(BuildContext context) => AnalysisScreen(
    imageFile: File(record.imagePath),
    results: record.savedResults,
    sampleType: record.sampleType,
    record: record,
    storageService: storageService,
  );
}
