import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'dart:convert';
import 'package:intl/intl.dart';

import 'package:bitcoin_blockchain_explorer/services/getblock.dart';
import 'package:bitcoin_blockchain_explorer/services/blockchain.dart';
import 'package:bitcoin_blockchain_explorer/providers/settings_provider.dart';

import 'package:bitcoin_blockchain_explorer/screens/settings.dart';
import 'package:bitcoin_blockchain_explorer/screens/search.dart';
import 'package:bitcoin_blockchain_explorer/screens/block.dart';
import 'package:bitcoin_blockchain_explorer/screens/about.dart';
import 'package:bitcoin_blockchain_explorer/screens/address_tracker.dart';
import 'package:bitcoin_blockchain_explorer/widgets/card.dart';

class NetworkStatusScreen extends ConsumerStatefulWidget {
  const NetworkStatusScreen({super.key,});

  @override
  ConsumerState<NetworkStatusScreen> createState() {
    return _NetworkStatusScreenState();
  }
}

class _NetworkStatusScreenState extends ConsumerState<NetworkStatusScreen> {
  String? _getblockToken;
  Map<String, dynamic>? _networkStatus;
  Map<String, dynamic>? _networkStatusError;
  bool _isNetworkStatusFetched = false;
  Widget? _scaffoldBody;

  _getNetworkStatus() async {
    // Estimate next halving, uses last block height and actual reward
    estimateNextHalving(blocks, blockreward) {
      final int height = blocks;
      const int blocksInterval = 210000;
      final int nextHalvingBlock = ((height + blocksInterval - 1) ~/ blocksInterval) * blocksInterval;
      final int blocksLeft = nextHalvingBlock - height;
      final int avgBlockTimeSec = 600; // 10 minutes
      final int secondsLeft = blocksLeft * avgBlockTimeSec;
      final Duration duration = Duration(seconds: secondsLeft);
      final DateTime estimatedDate = DateTime.now().add(duration);
      final double nextHalvingSubsidy = blockreward / 2;      
      return { 
        "nextHalvingBlock": nextHalvingBlock, 
        "blocksLeft": blocksLeft,
        "nextHalvingEstimatedDate": DateFormat.yMMMMd().add_jm().format(estimatedDate), 
        "nextHalvingSubsidy": nextHalvingSubsidy };
    }

    // Format for big numbers
    String formatCompact(double value, {int decimals = 2}) {
      if (!value.isFinite) return value.toString();

      final sign = value < 0 ? '-' : '';
      double absValue = value.abs();

      const List<String> suffixes = ['', 'K', 'M', 'B', 'T', 'P', 'E'];
      int idx = 0;

      while (absValue >= 1000 && idx < suffixes.length - 1) {
        absValue /= 1000;
        idx++;
      }

      String base = absValue.toStringAsFixed(decimals);

      if (base.contains('.')) {
        base = base.replaceAll(RegExp(r'0+$'), '');
        base = base.replaceAll(RegExp(r'\.$'), '');
      }

      return '$sign$base${suffixes[idx]}';
    }

    // Get NetworkStatus information
    try {
      //final getblockToken = ref.watch(settingsProvider).token;
      final getblockToken = _getblockToken!;
      final blocks = await fetchFromGetBlock(getblockToken, 'getblockcount', []);
      final hashrate = await fetchFromGetBlock(getblockToken, 'getnetworkhashps', []);
      final difficulty = await fetchFromGetBlock(getblockToken, 'getdifficulty', []);
      final lastBlockHash = await fetchFromGetBlock(getblockToken, 'getbestblockhash', []);
      final mempool = await fetchFromGetBlock(getblockToken, 'getmempoolinfo', []);
      final blockStats = await fetchFromGetBlock(getblockToken, 'getblockstats', [blocks['result']]);
      final estimatedfees = await fetchFromURL('https://mempool.space/api/v1/fees/recommended');      
      final blockchairstats = await fetchFromURL('https://api.blockchair.com/bitcoin/stats');
      final blockchairstatsdecoded = await jsonDecode(blockchairstats['data']);
      final totalcoins = await blockchairstatsdecoded['data']['circulation'];
      final rewardperblock = blockStats['result']['subsidy']/100000000;
      final nexthalving = estimateNextHalving(blocks['result'], rewardperblock);      

      final networkStatus = {
        "blocks": blocks['result'],
        "hashrate": formatCompact(hashrate['result']),
        "difficulty": formatCompact(difficulty['result']),
        "rewardperblock": rewardperblock,
        "mempool": mempool['result'],
        "estimatedfees": jsonDecode(estimatedfees['data']),
        "nexthalving": nexthalving,
        "totalcoins": formatCompact(totalcoins/100000000, decimals: 6),
        "lastblockhash": lastBlockHash['result'],
      };
      
      setState(() {
        _networkStatus = networkStatus;
      });
      _isNetworkStatusFetched = true;
    } catch(e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: Colors.cyanAccent,
          content: Text(e.toString()),
          duration: Duration(seconds: 5),
        ),        
      );
      if (!e.toString().contains('source: GetBlock, code: 404')) {              
        setState(() {
          _networkStatusError = { "information": e };
          _isNetworkStatusFetched = true;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    Widget? networkStatus;
    List<String>? mempoolTextList;
    List<String>? estimatedFeesTextList;
    List<String>? nextHalvingTextList; 

    _getblockToken = ref.watch(settingsProvider).token;

    if (!_isNetworkStatusFetched && _getblockToken != null && _getblockToken != '') { 
      _getNetworkStatus();
    }    

    if (_networkStatus != null) {
      mempoolTextList = [
        'Total Txs: ${_networkStatus!['mempool']['size']}',
        'Memory: ${_networkStatus!['mempool']['usage']}',
        'Total fee: ${_networkStatus!['mempool']['total_fee']}',
        'Minimum fee: ${_networkStatus!['mempool']['mempoolminfee']}',
      ];
      estimatedFeesTextList = [
        'Fastest: ${_networkStatus!['estimatedfees']['fastestFee']} sat/vB',
        'Half Hour: ${_networkStatus!['estimatedfees']['halfHourFee']} sat/vB',
        'Hour: ${_networkStatus!['estimatedfees']['hourFee']} sat/vB',
        'Economy: ${_networkStatus!['estimatedfees']['economyFee']} sat/vB',
        'Minimum: ${_networkStatus!['estimatedfees']['minimumFee']} sat/vB',
      ];
      nextHalvingTextList = [
        'Block Height: ${_networkStatus!['nexthalving']['nextHalvingBlock']}',
        'Blocks left: ${_networkStatus!['nexthalving']['blocksLeft']}',
        'ETA: ${_networkStatus!['nexthalving']['nextHalvingEstimatedDate']}',
        'Reward/block: ${_networkStatus!['nexthalving']['nextHalvingSubsidy']}',
      ];
      // Scaffold Body if NetworkStatus information exists
      networkStatus = Padding(
        padding: EdgeInsets.all(10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Block height
            ExplorerElementCard(
              onTap: null,
              elements: CardElements(
                title: 'Blocks',
                text: _networkStatus!['blocks'].toString(),
              )
            ),
            // Hashrate
            ExplorerElementCard(
              onTap: null,
              elements: CardElements(
                title: 'Global Hashrate',
                subtitle: 'H/s (Last 24h)',
                text: _networkStatus!['hashrate'].toString(),
              )
            ),
            // Difficulty
            ExplorerElementCard(
              onTap: null,
              elements: CardElements(
                title: 'Difficulty',
                text: _networkStatus!['difficulty'].toString(),
              )
            ),
            // Reward per block
            ExplorerElementCard(
              onTap: null,
              elements: CardElements(
                title: 'Reward/block',
                subtitle: 'Bitcoin units',
                text: _networkStatus!['rewardperblock'].toString(),
              )
            ),
            // Mempool
            ExplorerElementCard(
              onTap: null,
              elements: CardElements(
                tip: 'Fee: Bitcoin units',
                title: 'Mempool',
                subtitle: 'Transactions (Txs) waiting for confirmation...',
                textLines: mempoolTextList,
              )
            ),
            // Estimated fees
            ExplorerElementCard(
              onTap: null,
              elements: CardElements(
                tip: 'sat/vB (satoshi/virtual Byte)',
                title: 'Estimated Fees',
                subtitle: 'Tx fee to get a confirmation within...',
                textLines: estimatedFeesTextList,
              )
            ),
            // Next halving information
            ExplorerElementCard(
              onTap: null,
              elements: CardElements(
                title: 'Next Halving',
                textLines: nextHalvingTextList,
              )
            ),
            // Bitcoin supply
            ExplorerElementCard(
              onTap: null,
              elements: CardElements(
                title: 'Bitcoin Supply',
                subtitle: 'Bitcoin units (Max. 21M)',
                text: _networkStatus!['totalcoins'].toString(),
              )
            ),
          ],
        ),
      );
      setState(() {
        _scaffoldBody = networkStatus;
      });
    } else if (_networkStatusError != null) {
      setState(() {
        _scaffoldBody = Padding(
          padding: const EdgeInsets.all(8.0),
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: MediaQuery.of(context).size.height),
            child: Center(
              child: Text(
                _networkStatusError!["information"].toString(),
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Theme.of(context).colorScheme.onSurface,),
              ),
            )
          ),
        );
      });
    } else {
      // Scaffolf Body if NetworkStatus information is not ready
      setState(() {
        _scaffoldBody = ConstrainedBox(
          constraints: BoxConstraints(minHeight: MediaQuery.of(context).size.height),
          child: Center(
            child: CircularProgressIndicator(),
          ),
        );
      });
    }    

    return Scaffold(
      appBar: AppBar(
        title: Text('Mainnet Network Status'),
        actions: [
          // Update screen
          IconButton(
            onPressed: () {
              setState(() {
                _isNetworkStatusFetched = false;
                _networkStatus = null;
              });
            },
            icon: Icon(Icons.refresh),
          ),
          // Last Block screen
          IconButton(
            onPressed: () {
              if (_isNetworkStatusFetched) {
                Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (ctx) => BlockScreen(
                      blockHash: _networkStatus!['lastblockhash'],
                    ),
                  )
                );
              }
            },
            icon: Icon(Icons.currency_bitcoin),
          ),
          // Address tracker screen
          IconButton(
            onPressed: () {
              if (_isNetworkStatusFetched) {
                Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (ctx) => AddressTrackerScreen(),
                  )
                );
              }
            },
            icon: Icon(Icons.wallet),
          ),
          // Search screen
          IconButton(
            onPressed: () {
              Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (ctx) => SearchScreen(),
                )
              );
            },
            icon: Icon(Icons.search),
          ),
          // Settings screen
          IconButton(
            onPressed: () {
              Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (ctx) => SettingsScreen(),
                )
              );
            },
            icon: Icon(Icons.settings),
          ),
          // About screen
          IconButton(
            onPressed: () {
              Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (ctx) => AboutScreen(),
                )
              );
            },
            icon: Icon(Icons.info),
          ),
        ],
      ),
      body: SafeArea(child: SingleChildScrollView(child: _scaffoldBody)),
    );
  }
}