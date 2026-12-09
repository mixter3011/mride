import 'package:mride/injection.dart';
import 'package:go_router/go_router.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:mride/features/home/presentation/bloc/home_cubit.dart';
import 'package:mride/features/home/presentation/bloc/home_state.dart';
import 'package:mride/features/chat/presentation/bloc/chat_cubit.dart';
import 'presentation/chat_screen.dart';
import 'presentation/chat_list_screen.dart';

final chatRoutes = <GoRoute>[
  GoRoute(
    path: '/chat',
    name: 'chat-list',
    builder: (context, state) {
      final homeCubit = getIt<HomeCubit>();
      if (homeCubit.state is! HomeLoaded) {
        homeCubit.loadUserProfile();
      }

      final previousTab = state.extra as ChatToggleState?;

      return MultiBlocProvider(
        providers: [
          BlocProvider.value(value: homeCubit),
          BlocProvider(create: (_) => getIt<ChatCubit>()..loadChatRooms()),
        ],
        child: ChatListScreen(initialTab: previousTab),
      );
    },
  ),
  GoRoute(
    path: '/chat/:rideId',
    name: 'chat-conversation',
    builder: (context, state) {
      final rideId = int.parse(state.pathParameters['rideId']!);

      final homeCubit = getIt<HomeCubit>();
      if (homeCubit.state is! HomeLoaded) {
        homeCubit.loadUserProfile();
      }

      final previousTab = state.extra as ChatToggleState?;

      return MultiBlocProvider(
        providers: [
          BlocProvider.value(value: homeCubit),
          BlocProvider(
            create: (context) => getIt<ChatCubit>()..loadChatHistory(rideId),
          ),
        ],
        child: ChatScreen(
          chatId: rideId,
          isSubscription: false,
          previousTab: previousTab,
        ),
      );
    },
  ),
  GoRoute(
    path: '/subscription-chat/:subscriptionId',
    name: 'subscription-chat',
    builder: (context, state) {
      final subscriptionId = int.parse(state.pathParameters['subscriptionId']!);

      final homeCubit = getIt<HomeCubit>();
      if (homeCubit.state is! HomeLoaded) {
        homeCubit.loadUserProfile();
      }

      return MultiBlocProvider(
        providers: [
          BlocProvider.value(value: homeCubit),
          BlocProvider(
            create: (context) =>
                getIt<ChatCubit>()..loadSubscriptionChatHistory(subscriptionId),
          ),
        ],
        child: ChatScreen(chatId: subscriptionId, isSubscription: true),
      );
    },
  ),
];
