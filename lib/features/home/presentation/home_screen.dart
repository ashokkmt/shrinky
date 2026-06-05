import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Image Utility'),
      ),
      body: GridView.count(
        crossAxisCount: 2,
        padding: const EdgeInsets.all(16.0),
        crossAxisSpacing: 16.0,
        mainAxisSpacing: 16.0,
        children: [
          _buildFeatureCard(
            context: context,
            title: 'Converter',
            icon: Icons.transform,
            route: '/converter',
          ),
          _buildFeatureCard(
            context: context,
            title: 'Compressor',
            icon: Icons.compress,
            route: '/compressor',
          ),
          _buildFeatureCard(
            context: context,
            title: 'Resizer',
            icon: Icons.photo_size_select_large,
            route: '/resizer',
          ),
          _buildFeatureCard(
            context: context,
            title: 'Smart Optimizer',
            icon: Icons.auto_awesome,
            route: '/smart-optimizer',
          ),
        ],
      ),
    );
  }

  Widget _buildFeatureCard({
    required BuildContext context,
    required String title,
    required IconData icon,
    required String route,
  }) {
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => context.push(route),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 48),
            const SizedBox(height: 16),
            Text(title, style: Theme.of(context).textTheme.titleMedium),
          ],
        ),
      ),
    );
  }
}
