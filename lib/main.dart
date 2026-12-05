import 'dart:async';
import 'dart:io';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import 'firebase_options.dart';
import 'services/post_repository.dart';
import 'services/friend_repository.dart';
import 'services/chat_repository.dart';
import 'services/notification_repository.dart';
import 'services/media_storage_service.dart';
import 'services/comment_repository.dart';
import 'services/push_notification_service.dart';

// Keep screens safe in widget tests and offline preview shells where Firebase
// has not been initialized yet.
User? get currentUserOrNull =>
    Firebase.apps.isEmpty ? null : FirebaseAuth.instance.currentUser;

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(
    options: DefaultFirebaseOptions.currentPlatform,
  );
  runApp(const FriendsBookApp());
}

class AuthGate extends StatelessWidget {
  const AuthGate({super.key, required this.onToggleTheme});
  final VoidCallback onToggleTheme;

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<User?>(
      stream: FirebaseAuth.instance.authStateChanges(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Scaffold(
            body: Center(child: CircularProgressIndicator()),
          );
        }
        if (snapshot.hasError) {
          return Scaffold(
            body: Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Text('Unable to check your account. Please restart the app.\n${snapshot.error}'),
              ),
            ),
          );
        }
        return snapshot.data == null
            ? const AuthPage()
            : MainShell(onToggleTheme: onToggleTheme);
      },
    );
  }
}

class AuthPage extends StatefulWidget {
  const AuthPage({super.key});

  @override
  State<AuthPage> createState() => _AuthPageState();
}

class _AuthPageState extends State<AuthPage> {
  final _formKey = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _email = TextEditingController();
  final _password = TextEditingController();
  bool _isRegister = false;
  bool _busy = false;
  bool _obscurePassword = true;
  String? _error;

  @override
  void dispose() {
    _name.dispose();
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final auth = FirebaseAuth.instance;
      if (_isRegister) {
        final credential = await auth.createUserWithEmailAndPassword(
          email: _email.text.trim(),
          password: _password.text,
        );
        final user = credential.user;
        if (user != null) {
          final displayName = _name.text.trim();
          await user.updateDisplayName(displayName);
          await FirebaseFirestore.instance.collection('users').doc(user.uid).set({
            'uid': user.uid,
            'displayName': displayName,
            'email': user.email,
            'username': _email.text.trim().split('@').first.toLowerCase(),
            'photoUrl': null,
            'bio': '',
            'createdAt': FieldValue.serverTimestamp(),
            'updatedAt': FieldValue.serverTimestamp(),
          });
        }
      } else {
        await auth.signInWithEmailAndPassword(
          email: _email.text.trim(),
          password: _password.text,
        );
      }
    } on FirebaseAuthException catch (e) {
      if (mounted) setState(() => _error = _authError(e.code));
    } on FirebaseException catch (e) {
      if (mounted) {
        final detail = e.code == 'permission-denied'
            ? 'Firebase database access is blocked. Firestore rules need to be published.'
            : 'Firebase error: ${e.code}. Please check the Firebase project settings.';
        setState(() => _error = detail);
      }
    } catch (e) {
      if (mounted) setState(() => _error = 'Account setup failed (${e.runtimeType}). Please try again.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  String _authError(String code) {
    switch (code) {
      case 'email-already-in-use':
        return 'This email is already registered. Sign in instead.';
      case 'invalid-email':
        return 'Please enter a valid email address.';
      case 'weak-password':
        return 'Choose a stronger password with at least 6 characters.';
      case 'user-not-found':
      case 'wrong-password':
      case 'invalid-credential':
        return 'Email or password is incorrect.';
      case 'network-request-failed':
        return 'Network problem. Check your internet connection.';
      case 'too-many-requests':
        return 'Too many attempts. Please wait and try again later.';
      case 'operation-not-allowed':
        return 'Email/password sign-in is not enabled in Firebase Authentication.';
      case 'app-not-authorized':
        return 'This Android app is not authorized in the Firebase project.';
      default:
        return 'Sign-in failed (Firebase error: $code). Please check the email/password and Firebase Authentication settings.';
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 440),
              child: Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Icon(Icons.people_alt_rounded, size: 58, color: colors.primary),
                    const SizedBox(height: 14),
                    Text('Friends Book',
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.headlineMedium?.copyWith(fontWeight: FontWeight.w800)),
                    const SizedBox(height: 8),
                    Text(
                      _isRegister ? 'Create your account and meet your circle.' : 'Sign in to connect with your friends.',
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.bodyMedium,
                    ),
                    const SizedBox(height: 30),
                    if (_isRegister) ...[
                      TextFormField(
                        controller: _name,
                        textCapitalization: TextCapitalization.words,
                        decoration: const InputDecoration(labelText: 'Full name', prefixIcon: Icon(Icons.person_outline), border: OutlineInputBorder()),
                        validator: (v) => (v == null || v.trim().length < 2) ? 'Enter your name.' : null,
                      ),
                      const SizedBox(height: 14),
                    ],
                    TextFormField(
                      controller: _email,
                      keyboardType: TextInputType.emailAddress,
                      autocorrect: false,
                      decoration: const InputDecoration(labelText: 'Email address', prefixIcon: Icon(Icons.email_outlined), border: OutlineInputBorder()),
                      validator: (v) => (v == null || !v.contains('@') || !v.contains('.')) ? 'Enter a valid email.' : null,
                    ),
                    const SizedBox(height: 14),
                    TextFormField(
                      controller: _password,
                      obscureText: _obscurePassword,
                      decoration: InputDecoration(
                        labelText: 'Password',
                        prefixIcon: const Icon(Icons.lock_outline),
                        border: const OutlineInputBorder(),
                        suffixIcon: IconButton(
                          onPressed: () => setState(() => _obscurePassword = !_obscurePassword),
                          icon: Icon(_obscurePassword ? Icons.visibility_outlined : Icons.visibility_off_outlined),
                        ),
                      ),
                      validator: (v) => (v == null || v.length < 6) ? 'Password must be at least 6 characters.' : null,
                    ),
                    if (_error != null) ...[
                      const SizedBox(height: 14),
                      Text(_error!, style: TextStyle(color: colors.error)),
                    ],
                    const SizedBox(height: 22),
                    FilledButton(
                      onPressed: _busy ? null : _submit,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 13),
                        child: _busy
                            ? const SizedBox(height: 20, width: 20, child: CircularProgressIndicator(strokeWidth: 2))
                            : Text(_isRegister ? 'Create account' : 'Sign in'),
                      ),
                    ),
                    TextButton(
                      onPressed: _busy ? null : () => setState(() {
                        _isRegister = !_isRegister;
                        _error = null;
                      }),
                      child: Text(_isRegister ? 'Already have an account? Sign in' : 'New to Friends Book? Create account'),
                    ),
                    if (!_isRegister)
                      TextButton(
                        onPressed: _busy ? null : _resetPassword,
                        child: const Text('Forgot password?'),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _resetPassword() async {
    final email = _email.text.trim();
    if (!email.contains('@')) {
      setState(() => _error = 'Enter your email address first.');
      return;
    }
    try {
      await FirebaseAuth.instance.sendPasswordResetEmail(email: email);
      if (mounted) setState(() => _error = 'Password reset email sent. Check your inbox.');
    } on FirebaseAuthException catch (e) {
      if (mounted) setState(() => _error = _authError(e.code));
    }
  }
}

class FriendsBookApp extends StatefulWidget {
  const FriendsBookApp({super.key});

  @override
  State<FriendsBookApp> createState() => _FriendsBookAppState();
}

class _FriendsBookAppState extends State<FriendsBookApp> {
  ThemeMode _themeMode = ThemeMode.light;

  void _toggleTheme() {
    setState(() {
      _themeMode =
          _themeMode == ThemeMode.light ? ThemeMode.dark : ThemeMode.light;
    });
  }

  @override
  Widget build(BuildContext context) {
    const seed = Color(0xFF536477);
    return MaterialApp(
      title: 'Friends Book',
      debugShowCheckedModeBanner: false,
      themeMode: _themeMode,
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(
          seedColor: seed,
          brightness: Brightness.light,
          surface: const Color(0xFFF5F6F8),
        ),
        scaffoldBackgroundColor: const Color(0xFFF5F6F8),
        appBarTheme: const AppBarTheme(
          backgroundColor: Color(0xFFF5F6F8),
          surfaceTintColor: Colors.transparent,
          elevation: 0,
        ),
        cardTheme: CardThemeData(
          color: Colors.white,
          elevation: 0,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        ),
      ),
      darkTheme: ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(
          seedColor: seed,
          brightness: Brightness.dark,
        ),
        cardTheme: CardThemeData(
          elevation: 0,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        ),
      ),
      home: AuthGate(onToggleTheme: _toggleTheme),
    );
  }
}

class MainShell extends StatefulWidget {
  const MainShell({super.key, required this.onToggleTheme});
  final VoidCallback onToggleTheme;

  @override
  State<MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<MainShell> {
  int _index = 0;
  Stream<List<PostRecord>>? _feedStream;
  StreamSubscription<String>? _tokenSubscription;

  @override
  void initState() {
    super.initState();
    if (Firebase.apps.isNotEmpty) _feedStream = PostRepository().watchFeed();
    _registerPushToken();
  }

  Future<void> _registerPushToken() async {
    if (Firebase.apps.isEmpty) return;
    final user = currentUserOrNull;
    if (user == null) return;
    try {
      final messaging = PushNotificationService();
      final token = await messaging.requestPermissionAndGetToken();
      if (token != null && token.isNotEmpty) {
        await FirebaseFirestore.instance.collection('users').doc(user.uid)
            .collection('devices').doc(token).set({
          'token': token,
          'platform': 'android',
          'updatedAt': FieldValue.serverTimestamp(),
        });
      }
      _tokenSubscription = FirebaseMessaging.instance.onTokenRefresh.listen((newToken) {
        FirebaseFirestore.instance.collection('users').doc(user.uid)
            .collection('devices').doc(newToken).set({
          'token': newToken,
          'platform': 'android',
          'updatedAt': FieldValue.serverTimestamp(),
        });
      });
    } catch (_) {
      // Push permission is optional; the app remains usable if it is denied.
    }
  }

  @override
  void dispose() {
    _tokenSubscription?.cancel();
    super.dispose();
  }

  final List<Post> _posts = [
    Post(
      name: 'Aarav Sharma',
      handle: '@aarav.sharma',
      time: '12 min ago',
      text: 'A quiet morning, a fresh start. Hope everyone has a wonderful day.',
      initials: 'AS',
      likes: 128,
      comments: 18,
    ),
    Post(
      name: 'Meher Khan',
      handle: '@meher.k',
      time: '1 hr ago',
      text: 'Collect moments, not things. What made you smile today?',
      initials: 'MK',
      likes: 86,
      comments: 12,
    ),
  ];

  Future<void> _addPost(String text, {String? mediaUrl}) async {
    if (text.trim().isEmpty && (mediaUrl == null || mediaUrl.isEmpty)) return;
    final user = currentUserOrNull;
    if (_feedStream != null && user != null) {
      await PostRepository().createPost(authorId: user.uid, text: text, mediaUrl: mediaUrl);
      if (mounted) setState(() => _index = 0);
      return;
    }
    if (!mounted) return;
    setState(() {
      _posts.insert(
        0,
        Post(
          name: 'You',
          handle: '@your.profile',
          time: 'Just now',
          text: text.trim(),
          initials: 'Y',
          likes: 0,
          comments: 0,
        ),
      );
      _index = 0;
    });
  }

  @override
  Widget build(BuildContext context) {
    final pages = [
      HomePage(posts: _posts, onCreatePost: _showComposer, feed: _feedStream),
      const ExplorePage(),
      const FriendsPage(),
      const NotificationsPage(),
      const ProfilePage(),
    ];

    return Scaffold(
      body: SafeArea(
        child: IndexedStack(
          index: _index,
          children: pages,
        ),
      ),
      floatingActionButton: _index == 0
          ? FloatingActionButton(
              onPressed: _showComposer,
              child: const Icon(Icons.add),
            )
          : null,
      bottomNavigationBar: NavigationBar(
        selectedIndex: _index,
        onDestinationSelected: (value) => setState(() => _index = value),
        destinations: const [
          NavigationDestination(icon: Icon(Icons.home_outlined), selectedIcon: Icon(Icons.home), label: 'Home'),
          NavigationDestination(icon: Icon(Icons.explore_outlined), selectedIcon: Icon(Icons.explore), label: 'Explore'),
          NavigationDestination(icon: Icon(Icons.people_outline), selectedIcon: Icon(Icons.people), label: 'Friends'),
          NavigationDestination(icon: Icon(Icons.notifications_none), selectedIcon: Icon(Icons.notifications), label: 'Alerts'),
          NavigationDestination(icon: Icon(Icons.person_outline), selectedIcon: Icon(Icons.person), label: 'Profile'),
        ],
      ),
    );
  }

  Future<void> _showComposer() async {
    final controller = TextEditingController();
    final picker = ImagePicker();
    XFile? selectedImage;
    final result = await showModalBottomSheet<Map<String, dynamic>>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (sheetContext) => StatefulBuilder(
        builder: (sheetContext, setSheetState) => Padding(
          padding: EdgeInsets.only(
            left: 20,
            right: 20,
            top: 12,
            bottom: MediaQuery.of(sheetContext).viewInsets.bottom + 24,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Create a post', style: Theme.of(context).textTheme.titleLarge),
              const SizedBox(height: 16),
              TextField(
                controller: controller,
                autofocus: true,
                maxLines: 5,
                minLines: 3,
                decoration: const InputDecoration(
                  hintText: 'What would you like to share?',
                  border: OutlineInputBorder(),
                ),
              ),
              if (selectedImage != null) ...[
                const SizedBox(height: 12),
                ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: Image.file(File(selectedImage!.path), height: 150, width: double.infinity, fit: BoxFit.cover),
                ),
              ],
              const SizedBox(height: 12),
              OutlinedButton.icon(
                onPressed: () async {
                  final image = await picker.pickImage(source: ImageSource.gallery, imageQuality: 82, maxWidth: 1920, maxHeight: 1920);
                  if (image != null) setSheetState(() => selectedImage = image);
                },
                icon: const Icon(Icons.photo_outlined),
                label: Text(selectedImage == null ? 'Add photo' : 'Change photo'),
              ),
              const SizedBox(height: 12),
              SizedBox(
                width: double.infinity,
                child: FilledButton(
                  onPressed: () => Navigator.pop(sheetContext, {
                    'text': controller.text,
                    'image': selectedImage,
                  }),
                  child: const Text('Share post'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
    controller.dispose();
    if (result == null) return;
    final text = result['text'] as String? ?? '';
    final image = result['image'] as XFile?;
    String? mediaUrl;
    try {
      final user = currentUserOrNull;
      if (image != null && user != null) {
        mediaUrl = await MediaStorageService().uploadPostMedia(
          userId: user.uid,
          file: File(image.path),
          fileName: image.name,
        );
      }
      await _addPost(text, mediaUrl: mediaUrl);
    } catch (error) {
      if (mounted) {
        final detail = error is FirebaseException
            ? 'Photo upload failed (${error.code}): ${error.message ?? 'Check Firebase Storage.'}'
            : 'Photo upload failed (${error.runtimeType}). Please try again.';
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(detail)));
      }
    }
  }
}

class Post {
  Post({
    required this.name,
    required this.handle,
    required this.time,
    required this.text,
    required this.initials,
    required this.likes,
    required this.comments,
  });

  final String name;
  final String handle;
  final String time;
  final String text;
  final String initials;
  int likes;
  final int comments;
  bool liked = false;
}

class HomePage extends StatelessWidget {
  const HomePage({super.key, required this.posts, required this.onCreatePost, this.feed});
  final List<Post> posts;
  final VoidCallback onCreatePost;
  final Stream<List<PostRecord>>? feed;

  @override
  Widget build(BuildContext context) {
    return CustomScrollView(
      slivers: [
        SliverAppBar(
          floating: true,
          title: const Text('Friends Book', style: TextStyle(fontWeight: FontWeight.w800, letterSpacing: -0.5)),
          actions: [
            IconButton(
              tooltip: 'Messages',
              onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const MessagesPage())),
              icon: const Icon(Icons.chat_bubble_outline),
            ),
            IconButton(
              tooltip: 'Toggle theme',
              onPressed: () {
                final state = context.findAncestorStateOfType<_MainShellState>();
                state?.widget.onToggleTheme();
              },
              icon: const Icon(Icons.contrast_outlined),
            ),
            const SizedBox(width: 6),
          ],
        ),
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Your circle', style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold)),
                const SizedBox(height: 12),
                SizedBox(
                  height: 94,
                  child: ListView(
                    scrollDirection: Axis.horizontal,
                    children: const [
                      StoryBubble(name: 'Your story', initials: '+', isAdd: true),
                      StoryBubble(name: 'Aarav', initials: 'AS'),
                      StoryBubble(name: 'Meher', initials: 'MK'),
                      StoryBubble(name: 'Kabir', initials: 'KS'),
                      StoryBubble(name: 'Zoya', initials: 'Z'),
                      StoryBubble(name: 'Ishaan', initials: 'I'),
                    ],
                  ),
                ),
                const SizedBox(height: 10),
                Card(
                  child: InkWell(
                    borderRadius: BorderRadius.circular(20),
                    onTap: onCreatePost,
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Row(
                        children: [
                          const Avatar(initials: 'Y', size: 42),
                          const SizedBox(width: 12),
                          Expanded(child: Text('Share something with friends...', style: Theme.of(context).textTheme.bodyMedium)),
                          const Icon(Icons.add_circle_outline),
                        ],
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 8),
              ],
            ),
          ),
        ),
        if (feed == null)
          SliverList(
            delegate: SliverChildBuilderDelegate(
              (context, index) => PostCard(post: posts[index]),
              childCount: posts.length,
            ),
          )
        else
          SliverToBoxAdapter(
            child: StreamBuilder<List<PostRecord>>(
              stream: feed,
              builder: (context, snapshot) {
                if (snapshot.hasError) {
                  return const Padding(
                    padding: EdgeInsets.all(24),
                    child: Text('The feed could not be loaded. Please try again.'),
                  );
                }
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Padding(
                    padding: EdgeInsets.all(32),
                    child: Center(child: CircularProgressIndicator()),
                  );
                }
                final records = snapshot.data ?? const <PostRecord>[];
                if (records.isEmpty) {
                  return const Padding(
                    padding: EdgeInsets.all(28),
                    child: Center(child: Text('No posts yet. Share the first update with your circle.')),
                  );
                }
                return Column(
                  children: records.map((record) => CloudPostCard(post: record)).toList(),
                );
              },
            ),
          ),
        const SliverToBoxAdapter(child: SizedBox(height: 90)),
      ],
    );
  }
}

class StoryBubble extends StatelessWidget {
  const StoryBubble({super.key, required this.name, required this.initials, this.isAdd = false});
  final String name;
  final String initials;
  final bool isAdd;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 72,
      child: Column(
        children: [
          Container(
            padding: const EdgeInsets.all(3),
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(color: isAdd ? Theme.of(context).dividerColor : Theme.of(context).colorScheme.primary, width: 2),
            ),
            child: Avatar(initials: initials, size: 52, muted: isAdd),
          ),
          const SizedBox(height: 5),
          Text(name, maxLines: 1, overflow: TextOverflow.ellipsis, style: Theme.of(context).textTheme.labelSmall),
        ],
      ),
    );
  }
}

class Avatar extends StatelessWidget {
  const Avatar({super.key, required this.initials, this.size = 44, this.muted = false, this.imageUrl});
  final String initials;
  final double size;
  final bool muted;
  final String? imageUrl;

  @override
  Widget build(BuildContext context) {
    return CircleAvatar(
      radius: size / 2,
      backgroundColor: muted ? Theme.of(context).colorScheme.surfaceContainerHighest : Theme.of(context).colorScheme.primaryContainer,
      backgroundImage: imageUrl == null || imageUrl!.isEmpty ? null : NetworkImage(imageUrl!),
      child: imageUrl == null || imageUrl!.isEmpty
          ? Text(initials, style: TextStyle(fontWeight: FontWeight.bold, color: Theme.of(context).colorScheme.onPrimaryContainer))
          : null,
    );
  }
}

class CloudPostCard extends StatelessWidget {
  const CloudPostCard({super.key, required this.post});
  final PostRecord post;

  @override
  Widget build(BuildContext context) {
    final userId = currentUserOrNull?.uid;
    final likeRef = FirebaseFirestore.instance.collection('posts').doc(post.id)
        .collection('likes').doc(userId ?? '_signed_out');
    return FutureBuilder<DocumentSnapshot<Map<String, dynamic>>>(
      future: FirebaseFirestore.instance.collection('users').doc(post.authorId).get(),
      builder: (context, profileSnapshot) {
        final profile = profileSnapshot.data?.data();
        final name = profile?['displayName'] as String? ?? 'Friends Book member';
        final initials = name.trim().isEmpty ? 'F' : name.trim()[0].toUpperCase();
        return Card(
          margin: const EdgeInsets.fromLTRB(16, 6, 16, 10),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Avatar(initials: initials),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(name, style: const TextStyle(fontWeight: FontWeight.bold)),
                          Text(
                            post.createdAt == null ? 'Just now' : post.createdAt!.toLocal().toString(),
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      tooltip: 'Report post',
                      onPressed: () => showDialog<void>(
                        context: context,
                        builder: (dialogContext) => AlertDialog(
                          title: const Text('Report this post?'),
                          content: const Text('You can report content that feels unsafe or inappropriate.'),
                          actions: [
                            TextButton(
                              onPressed: () => Navigator.pop(dialogContext),
                              child: const Text('Cancel'),
                            ),
                            FilledButton(
                              onPressed: () async {
                                await FirebaseFirestore.instance.collection('reports').add({
                                  'reporterUid': userId,
                                  'targetType': 'post',
                                  'targetId': post.id,
                                  'reason': 'User reported this post',
                                  'createdAt': FieldValue.serverTimestamp(),
                                });
                                if (dialogContext.mounted) Navigator.pop(dialogContext);
                                if (context.mounted) {
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    const SnackBar(content: Text('Report submitted for review.')),
                                  );
                                }
                              },
                              child: const Text('Report'),
                            ),
                          ],
                        ),
                      ),
                      icon: const Icon(Icons.more_horiz),
                    ),
                  ],
                ),
                if (post.text.isNotEmpty) ...[
                  const SizedBox(height: 14),
                  Text(post.text, style: Theme.of(context).textTheme.bodyLarge),
                ],
                if (post.mediaUrl != null && post.mediaUrl!.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(14),
                    child: Image.network(
                      post.mediaUrl!,
                      fit: BoxFit.cover,
                      errorBuilder: (_, __, ___) => const Text('Media could not be loaded.'),
                    ),
                  ),
                ],
                const SizedBox(height: 12),
                StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
                  stream: likeRef.snapshots(),
                  builder: (context, likeSnapshot) {
                    final liked = likeSnapshot.data?.exists ?? false;
                    return Row(
                      children: [
                        TextButton.icon(
                          onPressed: userId == null ? null : () => PostRepository().toggleLike(
                            postId: post.id,
                            userId: userId,
                            currentlyLiked: liked,
                          ),
                          icon: Icon(liked ? Icons.favorite : Icons.favorite_border),
                          label: Text(post.likeCount.toString()),
                        ),
                        StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
                          stream: FirebaseFirestore.instance.collection('posts')
                              .doc(post.id).collection('comments').snapshots(),
                          builder: (context, comments) {
                            final count = comments.data?.docs.length ?? 0;
                            return TextButton.icon(
                              onPressed: () => Navigator.push(context, MaterialPageRoute(
                                builder: (_) => CommentsPage(postId: post.id),
                              )),
                              icon: const Icon(Icons.mode_comment_outlined),
                              label: Text(count.toString()),
                            );
                          },
                        ),
                      ],
                    );
                  },
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class PostCard extends StatefulWidget {
  const PostCard({super.key, required this.post});
  final Post post;

  @override
  State<PostCard> createState() => _PostCardState();
}

class _PostCardState extends State<PostCard> {
  @override
  Widget build(BuildContext context) {
    final post = widget.post;
    return Card(
      margin: const EdgeInsets.fromLTRB(16, 6, 16, 10),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Avatar(initials: post.initials),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(post.name, style: const TextStyle(fontWeight: FontWeight.bold)),
                      Text('${post.handle} · ${post.time}', style: Theme.of(context).textTheme.bodySmall),
                    ],
                  ),
                ),
                IconButton(onPressed: () {}, icon: const Icon(Icons.more_horiz)),
              ],
            ),
            const SizedBox(height: 14),
            Text(post.text, style: Theme.of(context).textTheme.bodyLarge),
            const SizedBox(height: 16),
            Divider(color: Theme.of(context).dividerColor.withValues(alpha: 0.5)),
            Row(
              children: [
                TextButton.icon(
                  onPressed: () => setState(() {
                    post.liked = !post.liked;
                    post.likes += post.liked ? 1 : -1;
                  }),
                  icon: Icon(post.liked ? Icons.favorite : Icons.favorite_border, color: post.liked ? Colors.redAccent : null),
                  label: Text('${post.likes}'),
                ),
                TextButton.icon(onPressed: () {}, icon: const Icon(Icons.mode_comment_outlined), label: Text('${post.comments}')),
                const Spacer(),
                IconButton(onPressed: () {}, icon: const Icon(Icons.share_outlined)),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class ExplorePage extends StatefulWidget {
  const ExplorePage({super.key});

  @override
  State<ExplorePage> createState() => _ExplorePageState();
}

class _ExplorePageState extends State<ExplorePage> {
  final _search = TextEditingController();
  bool _sending = false;

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _sendRequest(String targetUid) async {
    final user = currentUserOrNull;
    if (user == null || _sending) return;
    setState(() => _sending = true);
    try {
      await FriendRepository().sendRequest(fromUid: user.uid, toUid: targetUid);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Friend request sent.')),
        );
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not send the request. Please try again.')),
        );
      }
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = currentUserOrNull;
    return PageScaffold(
      title: 'Explore',
      subtitle: 'Find people and grow your circle.',
      child: Column(
        children: [
          TextField(
            controller: _search,
            onChanged: (_) => setState(() {}),
            decoration: const InputDecoration(
              prefixIcon: Icon(Icons.search),
              hintText: 'Search people by name or username',
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 20),
          const SectionHeading('People on Friends Book'),
          if (user == null)
            const Text('Sign in to discover people.')
          else
            StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
              stream: FirebaseFirestore.instance.collection('users')
                  .orderBy('createdAt', descending: true).limit(50).snapshots(),
              builder: (context, snapshot) {
                if (snapshot.hasError) return const Text('Could not load people right now.');
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Center(child: CircularProgressIndicator());
                }
                final query = _search.text.trim().toLowerCase();
                final users = (snapshot.data?.docs ?? [])
                    .where((doc) => doc.id != user.uid)
                    .where((doc) {
                      final data = doc.data();
                      final name = (data['displayName'] as String? ?? '').toLowerCase();
                      final username = (data['username'] as String? ?? '').toLowerCase();
                      return query.isEmpty || name.contains(query) || username.contains(query);
                    }).toList();
                if (users.isEmpty) return const Text('No matching people found.');
                return Column(
                  children: users.map((doc) {
                    final data = doc.data();
                    final name = data['displayName'] as String? ?? 'Friends Book member';
                    final username = data['username'] as String? ?? '';
                    return Card(
                      margin: const EdgeInsets.only(bottom: 8),
                      child: ListTile(
                        leading: Avatar(initials: name.isEmpty ? 'F' : name[0].toUpperCase()),
                        title: Text(name),
                        subtitle: Text(username.isEmpty ? 'Friends Book member' : '@$username'),
                        trailing: FilledButton.tonal(
                          onPressed: _sending ? null : () => _sendRequest(doc.id),
                          child: const Text('Add'),
                        ),
                      ),
                    );
                  }).toList(),
                );
              },
            ),
        ],
      ),
    );
  }
}

class FriendsPage extends StatelessWidget {
  const FriendsPage({super.key});

  @override
  Widget build(BuildContext context) {
    final user = currentUserOrNull;
    if (user == null) {
      return const PageScaffold(
        title: 'Friends',
        subtitle: 'Sign in to manage your circle.',
        child: SizedBox.shrink(),
      );
    }
    final repository = FriendRepository();
    return PageScaffold(
      title: 'Friends',
      subtitle: 'Manage requests and your connected friends.',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SectionHeading('Friend requests'),
          StreamBuilder<List<FriendRequestRecord>>(
            stream: repository.watchIncoming(user.uid),
            builder: (context, snapshot) {
              if (snapshot.hasError) {
                return const Text('Could not load friend requests.');
              }
              if (snapshot.connectionState == ConnectionState.waiting) {
                return const Center(child: CircularProgressIndicator());
              }
              final requests = snapshot.data ?? const <FriendRequestRecord>[];
              if (requests.isEmpty) return const Text('No pending friend requests.');
              return Column(
                children: requests.map((request) => FutureBuilder<DocumentSnapshot<Map<String, dynamic>>>(
                  future: FirebaseFirestore.instance.collection('users').doc(request.fromUid).get(),
                  builder: (context, profile) {
                    final name = profile.data?.data()?['displayName'] as String? ?? 'Friends Book member';
                    final initials = name.isEmpty ? 'F' : name[0].toUpperCase();
                    return Card(
                      margin: const EdgeInsets.only(bottom: 8),
                      child: ListTile(
                        leading: Avatar(initials: initials),
                        title: Text(name),
                        subtitle: const Text('Wants to connect'),
                        trailing: Wrap(
                          spacing: 4,
                          children: [
                            IconButton(
                              tooltip: 'Accept request',
                              onPressed: () => repository.respond(requestId: request.id, status: 'accepted'),
                              icon: const Icon(Icons.check_circle_outline),
                            ),
                            IconButton(
                              tooltip: 'Decline request',
                              onPressed: () => repository.respond(requestId: request.id, status: 'declined'),
                              icon: const Icon(Icons.close),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                )).toList(),
              );
            },
          ),
          const SizedBox(height: 22),
          const SectionHeading('Your friends'),
          StreamBuilder<List<FriendRequestRecord>>(
            stream: repository.watchAccepted(user.uid),
            builder: (context, snapshot) {
              if (snapshot.hasError) return const Text('Could not load your friends.');
              if (snapshot.connectionState == ConnectionState.waiting) {
                return const Center(child: CircularProgressIndicator());
              }
              final friends = snapshot.data ?? const <FriendRequestRecord>[];
              if (friends.isEmpty) return const Text('Your accepted connections will appear here.');
              return Column(
                children: friends.map((friend) {
                  final friendUid = friend.fromUid == user.uid ? friend.toUid : friend.fromUid;
                  return FutureBuilder<DocumentSnapshot<Map<String, dynamic>>>(
                    future: FirebaseFirestore.instance.collection('users').doc(friendUid).get(),
                    builder: (context, profile) {
                      final name = profile.data?.data()?['displayName'] as String? ?? 'Friends Book member';
                      return Card(
                        margin: const EdgeInsets.only(bottom: 8),
                        child: ListTile(
                          leading: Avatar(initials: name.isEmpty ? 'F' : name[0].toUpperCase()),
                          title: Text(name),
                          subtitle: const Text('Connected · Tap to message'),
                          onTap: () async {
                            final conversationId = await ChatRepository().openConversation(
                              currentUid: user.uid,
                              otherUid: friendUid,
                            );
                            if (context.mounted) {
                              Navigator.push(context, MaterialPageRoute(
                                builder: (_) => ChatPage(
                                  conversationId: conversationId,
                                  otherUid: friendUid,
                                  title: name,
                                ),
                              ));
                            }
                          },
                        ),
                      );
                    },
                  );
                }).toList(),
              );
            },
          ),
        ],
      ),
    );
  }
}

class NotificationsPage extends StatelessWidget {
  const NotificationsPage({super.key});

  @override
  Widget build(BuildContext context) {
    final user = currentUserOrNull;
    if (user == null) {
      return const PageScaffold(
        title: 'Notifications',
        subtitle: 'Sign in to see your updates.',
        child: SizedBox.shrink(),
      );
    }
    return PageScaffold(
      title: 'Notifications',
      subtitle: 'Updates from your Friends Book circle.',
      child: StreamBuilder<List<AppNotification>>(
        stream: NotificationRepository().watchForUser(user.uid),
        builder: (context, snapshot) {
          if (snapshot.hasError) return const Text('Could not load notifications.');
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          final notifications = snapshot.data ?? const <AppNotification>[];
          if (notifications.isEmpty) return const Text('You are all caught up.');
          return Column(
            children: notifications.map((item) => Card(
              margin: const EdgeInsets.only(bottom: 8),
              child: ListTile(
                leading: CircleAvatar(
                  child: Icon(item.type == 'friend_request' || item.type == 'friend_accepted'
                      ? Icons.person_add_alt_1
                      : Icons.notifications_outlined),
                ),
                title: Text(item.title),
                subtitle: Text(item.body),
                trailing: item.createdAt == null
                    ? null
                    : Text(
                        '${item.createdAt!.toLocal().hour.toString().padLeft(2, '0')}:${item.createdAt!.toLocal().minute.toString().padLeft(2, '0')}',
                        style: Theme.of(context).textTheme.labelSmall,
                      ),
                onTap: () {
                  if (!item.read) {
                    NotificationRepository().markRead(item.id);
                  }
                },
              ),
            )).toList(),
          );
        },
      ),
    );
  }
}

class ProfilePage extends StatefulWidget {
  const ProfilePage({super.key});

  @override
  State<ProfilePage> createState() => _ProfilePageState();
}

class _ProfilePageState extends State<ProfilePage> {
  bool _saving = false;

  Future<void> _editProfile(Map<String, dynamic> profile) async {
    final user = currentUserOrNull;
    if (user == null) return;
    final name = TextEditingController(text: profile['displayName'] as String? ?? user.displayName ?? '');
    final bio = TextEditingController(text: profile['bio'] as String? ?? '');
    final result = await showDialog<Map<String, String>>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Edit profile'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: name,
              maxLength: 60,
              textCapitalization: TextCapitalization.words,
              decoration: const InputDecoration(labelText: 'Name'),
            ),
            TextField(
              controller: bio,
              maxLength: 160,
              maxLines: 3,
              decoration: const InputDecoration(labelText: 'Bio'),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, {
              'name': name.text.trim(),
              'bio': bio.text.trim(),
            }),
            child: const Text('Save'),
          ),
        ],
      ),
    );
    name.dispose();
    bio.dispose();
    if (result == null || result['name']!.length < 2) return;
    setState(() => _saving = true);
    try {
      await user.updateDisplayName(result['name']);
      await FirebaseFirestore.instance.collection('users').doc(user.uid).set({
        'uid': user.uid,
        'displayName': result['name'],
        'bio': result['bio'],
        'updatedAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Profile could not be updated. Please try again.')),
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _changePhoto() async {
    final user = currentUserOrNull;
    if (user == null) return;
    final image = await ImagePicker().pickImage(source: ImageSource.gallery, imageQuality: 85, maxWidth: 1200, maxHeight: 1200);
    if (image == null) return;
    setState(() => _saving = true);
    try {
      final url = await MediaStorageService().uploadProfilePhoto(
        userId: user.uid,
        file: File(image.path),
      );
      await FirebaseFirestore.instance.collection('users').doc(user.uid).set({
        'photoUrl': url,
        'updatedAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));
    } catch (error) {
      if (mounted) {
        final detail = error is FirebaseException
            ? 'Profile photo upload failed (${error.code}): ${error.message ?? 'Check Firebase Storage.'}'
            : 'Profile photo upload failed (${error.runtimeType}). Please try again.';
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(detail)));
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = currentUserOrNull;
    if (user == null) {
      return const PageScaffold(
        title: 'Your profile',
        subtitle: 'Sign in to view your profile.',
        child: SizedBox.shrink(),
      );
    }
    return PageScaffold(
      title: 'Your profile',
      subtitle: 'Make your profile yours.',
      child: StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
        stream: FirebaseFirestore.instance.collection('users').doc(user.uid).snapshots(),
        builder: (context, snapshot) {
          final profile = snapshot.data?.data() ?? <String, dynamic>{};
          final name = profile['displayName'] as String? ?? user.displayName ?? 'Your Name';
          final bio = profile['bio'] as String? ?? '';
          return Column(
            children: [
              const SizedBox(height: 12),
              Stack(
                children: [
                  Avatar(
                    initials: name.isEmpty ? 'Y' : name[0].toUpperCase(),
                    size: 88,
                    imageUrl: profile['photoUrl'] as String?,
                  ),
                  Positioned(
                    right: 0,
                    bottom: 0,
                    child: IconButton.filledTonal(
                      tooltip: 'Change profile photo',
                      onPressed: _saving ? null : _changePhoto,
                      icon: const Icon(Icons.camera_alt_outlined, size: 18),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Text(name, style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold)),
              Text(user.email ?? '', style: Theme.of(context).textTheme.bodyMedium),
              if (bio.isNotEmpty) ...[
                const SizedBox(height: 8),
                Text(bio, textAlign: TextAlign.center),
              ],
              const SizedBox(height: 18),
              const Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: [
                  StatItem(value: '—', label: 'Posts'),
                  StatItem(value: '—', label: 'Friends'),
                  StatItem(value: '—', label: 'Photos'),
                ],
              ),
              const SizedBox(height: 24),
              ListTile(
                leading: const Icon(Icons.edit_outlined),
                title: const Text('Edit profile'),
                trailing: _saving
                    ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                    : const Icon(Icons.chevron_right),
                onTap: _saving ? null : () => _editProfile(profile),
              ),
              const ListTile(leading: Icon(Icons.bookmark_border), title: Text('Saved posts'), trailing: Icon(Icons.chevron_right)),
              const ListTile(leading: Icon(Icons.settings_outlined), title: Text('Settings and privacy'), trailing: Icon(Icons.chevron_right)),
              ListTile(
                leading: const Icon(Icons.logout),
                title: const Text('Sign out'),
                onTap: () => FirebaseAuth.instance.signOut(),
              ),
            ],
          );
        },
      ),
    );
  }
}

class MessagesPage extends StatelessWidget {
  const MessagesPage({super.key});

  @override
  Widget build(BuildContext context) {
    final user = currentUserOrNull;
    if (user == null) {
      return const Scaffold(body: Center(child: Text('Sign in to view messages.')));
    }
    return Scaffold(
      appBar: AppBar(title: const Text('Messages')),
      body: StreamBuilder<List<ChatConversation>>(
        stream: ChatRepository().watchConversations(user.uid),
        builder: (context, snapshot) {
          if (snapshot.hasError) return const Center(child: Text('Could not load conversations.'));
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          final conversations = snapshot.data ?? const <ChatConversation>[];
          if (conversations.isEmpty) {
            return const Center(child: Text('No messages yet. Open a friend profile to start a conversation.'));
          }
          return ListView.builder(
            itemCount: conversations.length,
            itemBuilder: (context, index) {
              final conversation = conversations[index];
              final otherUid = conversation.memberIds.firstWhere(
                (id) => id != user.uid,
                orElse: () => '',
              );
              return FutureBuilder<DocumentSnapshot<Map<String, dynamic>>>(
                future: FirebaseFirestore.instance.collection('users').doc(otherUid).get(),
                builder: (context, profile) {
                  final name = profile.data?.data()?['displayName'] as String? ?? 'Friends Book member';
                  return ListTile(
                    leading: Avatar(initials: name.isEmpty ? 'F' : name[0].toUpperCase()),
                    title: Text(name),
                    subtitle: Text(conversation.lastMessage.isEmpty ? 'Start a conversation' : conversation.lastMessage,
                      maxLines: 1, overflow: TextOverflow.ellipsis),
                    onTap: () => Navigator.push(context, MaterialPageRoute(
                      builder: (_) => ChatPage(
                        conversationId: conversation.id,
                        otherUid: otherUid,
                        title: name,
                      ),
                    )),
                  );
                },
              );
            },
          );
        },
      ),
    );
  }
}

class CommentsPage extends StatefulWidget {
  const CommentsPage({super.key, required this.postId});
  final String postId;

  @override
  State<CommentsPage> createState() => _CommentsPageState();
}

class _CommentsPageState extends State<CommentsPage> {
  final _controller = TextEditingController();
  bool _sending = false;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    final user = currentUserOrNull;
    if (user == null || _controller.text.trim().isEmpty || _sending) return;
    setState(() => _sending = true);
    try {
      await CommentRepository().addComment(
        postId: widget.postId,
        authorId: user.uid,
        text: _controller.text,
      );
      _controller.clear();
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Comment could not be added. Please try again.')),
        );
      }
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Comments')),
      body: Column(
        children: [
          Expanded(
            child: StreamBuilder<List<PostComment>>(
              stream: CommentRepository().watchComments(widget.postId),
              builder: (context, snapshot) {
                if (snapshot.hasError) return const Center(child: Text('Could not load comments.'));
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Center(child: CircularProgressIndicator());
                }
                final comments = snapshot.data ?? const <PostComment>[];
                if (comments.isEmpty) return const Center(child: Text('Be the first to comment.'));
                return ListView.builder(
                  padding: const EdgeInsets.all(16),
                  itemCount: comments.length,
                  itemBuilder: (context, index) {
                    final comment = comments[index];
                    return FutureBuilder<DocumentSnapshot<Map<String, dynamic>>>(
                      future: FirebaseFirestore.instance.collection('users').doc(comment.authorId).get(),
                      builder: (context, profile) {
                        final name = profile.data?.data()?['displayName'] as String? ?? 'Friends Book member';
                        return ListTile(
                          leading: Avatar(initials: name.isEmpty ? 'F' : name[0].toUpperCase()),
                          title: Text(name),
                          subtitle: Text(comment.text),
                        );
                      },
                    );
                  },
                );
              },
            ),
          ),
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
              child: Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _controller,
                      maxLength: 2000,
                      maxLines: 3,
                      minLines: 1,
                      decoration: const InputDecoration(
                        hintText: 'Write a comment',
                        border: OutlineInputBorder(),
                        counterText: '',
                      ),
                      onSubmitted: (_) => _send(),
                    ),
                  ),
                  const SizedBox(width: 8),
                  IconButton.filled(
                    onPressed: _sending ? null : _send,
                    icon: const Icon(Icons.send),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class ChatPage extends StatefulWidget {
  const ChatPage({
    super.key,
    required this.conversationId,
    required this.otherUid,
    required this.title,
  });

  final String conversationId;
  final String otherUid;
  final String title;

  @override
  State<ChatPage> createState() => _ChatPageState();
}

class _ChatPageState extends State<ChatPage> {
  final _controller = TextEditingController();
  bool _sending = false;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    final user = currentUserOrNull;
    final text = _controller.text.trim();
    if (user == null || text.isEmpty || _sending) return;
    setState(() => _sending = true);
    try {
      await ChatRepository().sendMessage(
        conversationId: widget.conversationId,
        authorId: user.uid,
        text: text,
      );
      _controller.clear();
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Message could not be sent. Please try again.')),
        );
      }
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = currentUserOrNull;
    return Scaffold(
      appBar: AppBar(title: Text(widget.title)),
      body: Column(
        children: [
          Expanded(
            child: StreamBuilder<List<ChatMessage>>(
              stream: ChatRepository().watchMessages(widget.conversationId),
              builder: (context, snapshot) {
                if (snapshot.hasError) return const Center(child: Text('Could not load messages.'));
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Center(child: CircularProgressIndicator());
                }
                final messages = snapshot.data ?? const <ChatMessage>[];
                if (messages.isEmpty) return const Center(child: Text('Say hello to start chatting.'));
                return ListView.builder(
                  padding: const EdgeInsets.all(16),
                  itemCount: messages.length,
                  itemBuilder: (context, index) {
                    final message = messages[index];
                    final mine = message.authorId == user?.uid;
                    return Align(
                      alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
                      child: Container(
                        constraints: BoxConstraints(maxWidth: MediaQuery.of(context).size.width * 0.78),
                        margin: const EdgeInsets.only(bottom: 10),
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                        decoration: BoxDecoration(
                          color: mine ? Theme.of(context).colorScheme.primaryContainer : Theme.of(context).colorScheme.surfaceContainerHighest,
                          borderRadius: BorderRadius.circular(16),
                        ),
                        child: Text(message.text),
                      ),
                    );
                  },
                );
              },
            ),
          ),
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
              child: Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _controller,
                      minLines: 1,
                      maxLines: 4,
                      maxLength: 5000,
                      decoration: const InputDecoration(
                        hintText: 'Write a message',
                        border: OutlineInputBorder(),
                        counterText: '',
                      ),
                      onSubmitted: (_) => _send(),
                    ),
                  ),
                  const SizedBox(width: 8),
                  IconButton.filled(
                    onPressed: _sending ? null : _send,
                    icon: _sending
                        ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                        : const Icon(Icons.send),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class PageScaffold extends StatelessWidget {
  const PageScaffold({super.key, required this.title, required this.subtitle, required this.child});
  final String title;
  final String subtitle;
  final Widget child;
  @override
  Widget build(BuildContext context) => CustomScrollView(
    slivers: [
      SliverAppBar(floating: true, title: Text(title, style: const TextStyle(fontWeight: FontWeight.bold))),
      SliverToBoxAdapter(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(subtitle, style: Theme.of(context).textTheme.bodyMedium),
              const SizedBox(height: 20),
              child,
            ],
          ),
        ),
      ),
    ],
  );
}

class SectionHeading extends StatelessWidget {
  const SectionHeading(this.title, {super.key});
  final String title;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: Align(alignment: Alignment.centerLeft, child: Text(title, style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold))),
  );
}

class SuggestionTile extends StatelessWidget {
  const SuggestionTile({super.key, required this.initials, required this.name, required this.detail, this.actionLabel = 'Add'});
  final String initials;
  final String name;
  final String detail;
  final String actionLabel;
  @override
  Widget build(BuildContext context) => Card(
    margin: const EdgeInsets.only(bottom: 8),
    child: ListTile(
      leading: Avatar(initials: initials),
      title: Text(name, style: const TextStyle(fontWeight: FontWeight.w600)),
      subtitle: Text(detail),
      trailing: FilledButton.tonal(onPressed: () {}, child: Text(actionLabel)),
    ),
  );
}

class NotificationTile extends StatelessWidget {
  const NotificationTile({super.key, required this.icon, required this.title, required this.time});
  final IconData icon;
  final String title;
  final String time;
  @override
  Widget build(BuildContext context) => Card(
    margin: const EdgeInsets.only(bottom: 8),
    child: ListTile(
      leading: CircleAvatar(child: Icon(icon)),
      title: Text(title),
      subtitle: Text(time),
    ),
  );
}

class StatItem extends StatelessWidget {
  const StatItem({super.key, required this.value, required this.label});
  final String value;
  final String label;
  @override
  Widget build(BuildContext context) => Column(
    children: [
      Text(value, style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold)),
      Text(label, style: Theme.of(context).textTheme.bodySmall),
    ],
  );
}
