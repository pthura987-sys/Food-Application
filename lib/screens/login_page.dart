import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'home_page.dart';

class LoginPage extends StatefulWidget {
  const LoginPage({super.key});

  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  final TextEditingController usernameController = TextEditingController();
  final TextEditingController emailController = TextEditingController();
  final TextEditingController passwordController = TextEditingController();

  bool obscurePassword = true;
  bool isLoading = false;
  bool isSignUp = false;

  Future<void> authenticateUser() async {
    final String username = usernameController.text.trim();
    final String email = emailController.text.trim();
    final String password = passwordController.text;

    if (email.isEmpty || password.isEmpty || (isSignUp && username.isEmpty)) {
      _showSnackBar('Please fill in all required fields!');
      return;
    }

    if (!email.contains('@') || !email.contains('.')) {
      _showSnackBar('Please enter a valid email!');
      return;
    }

    if (password.length < 6) {
      _showSnackBar('Password must be at least 6 characters!');
      return;
    }

    setState(() {
      isLoading = true;
    });

    try {
      final FirebaseAuth auth = FirebaseAuth.instance;
      final FirebaseFirestore firestore = FirebaseFirestore.instance;

      UserCredential credential;

      if (isSignUp) {
        credential = await auth.createUserWithEmailAndPassword(
          email: email,
          password: password,
        );

        final User? user = credential.user;
        if (user != null) {
          await firestore.collection('users').doc(user.uid).set({
            'uid': user.uid,
            'username': username,
            'email': email,
            'createdAt': FieldValue.serverTimestamp(),
          });
        }
      } else {
        credential = await auth.signInWithEmailAndPassword(
          email: email,
          password: password,
        );

        final User? user = credential.user;
        if (user != null) {
          final Map<String, dynamic> userData = {
            'email': email,
            'lastLogin': FieldValue.serverTimestamp(),
          };
          if (username.isNotEmpty) {
            userData['username'] = username;
          }
          await firestore
              .collection('users')
              .doc(user.uid)
              .set(userData, SetOptions(merge: true));
        }
      }

      if (!mounted) return;

      Navigator.pushReplacement(
        context,
        MaterialPageRoute(
          builder: (context) => const HomePage(),
        ),
      );
    } on FirebaseAuthException catch (e) {
      String message = e.message ?? 'Authentication failed!';
      if (e.code == 'user-not-found') {
        message = 'No account found for this email. Try Sign Up!';
      } else if (e.code == 'wrong-password' || e.code == 'invalid-credential') {
        message = 'Invalid email or password!';
      } else if (e.code == 'email-already-in-use') {
        message = 'This email is already registered. Try Login!';
      } else if (e.code == 'weak-password') {
        message = 'Password is too weak!';
      }
      _showSnackBar(message);
    } catch (e) {
      _showSnackBar('Something went wrong: $e');
    } finally {
      if (mounted) {
        setState(() {
          isLoading = false;
        });
      }
    }
  }

  void _showSnackBar(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message)),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(isSignUp ? 'Sign Up' : 'Login'),
        backgroundColor: Colors.deepOrange,
        foregroundColor: Colors.white,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const SizedBox(height: 24),
            const Icon(
              Icons.restaurant,
              size: 80,
              color: Colors.deepOrange,
            ),
            const SizedBox(height: 12),
            Text(
              isSignUp ? 'Create Account' : 'Welcome Back!',
              style: const TextStyle(
                fontSize: 26,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              isSignUp
                  ? 'Sign up to start ordering food'
                  : 'Sign in to order your favorite food',
              style: const TextStyle(
                color: Colors.grey,
                fontSize: 15,
              ),
            ),
            const SizedBox(height: 30),
            TextField(
              controller: usernameController,
              decoration: InputDecoration(
                labelText: isSignUp ? 'Username' : 'Username (Optional)',
                prefixIcon: const Icon(Icons.person),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: emailController,
              keyboardType: TextInputType.emailAddress,
              decoration: InputDecoration(
                labelText: 'Email',
                prefixIcon: const Icon(Icons.email),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: passwordController,
              obscureText: obscurePassword,
              decoration: InputDecoration(
                labelText: 'Password',
                prefixIcon: const Icon(Icons.lock),
                suffixIcon: IconButton(
                  icon: Icon(
                    obscurePassword ? Icons.visibility_off : Icons.visibility,
                  ),
                  onPressed: () {
                    setState(() {
                      obscurePassword = !obscurePassword;
                    });
                  },
                ),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
            ),
            const SizedBox(height: 24),
            SizedBox(
              width: double.infinity,
              height: 50,
              child: ElevatedButton(
                onPressed: isLoading ? null : authenticateUser,
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.deepOrange,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                child: isLoading
                    ? const SizedBox(
                        width: 24,
                        height: 24,
                        child: CircularProgressIndicator(
                          color: Colors.white,
                          strokeWidth: 2.5,
                        ),
                      )
                    : Text(
                        isSignUp ? 'Sign Up' : 'Login',
                        style: const TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
              ),
            ),
            const SizedBox(height: 12),
            TextButton(
              onPressed: isLoading
                  ? null
                  : () {
                      setState(() {
                        isSignUp = !isSignUp;
                      });
                    },
              child: Text(
                isSignUp
                    ? 'Already have an account? Login'
                    : "Don't have an account? Sign Up",
                style: const TextStyle(color: Colors.deepOrange),
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  void dispose() {
    usernameController.dispose();
    emailController.dispose();
    passwordController.dispose();
    super.dispose();
  }
}