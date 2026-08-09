import 'package:flutter/material.dart';

class Player {
  final String name;
  final Color color;
  int totalScore;

  Player({
    required this.name,
    required this.color,
    this.totalScore = 0,
  });
}