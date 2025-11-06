import 'dart:convert';
import 'package:flutter/services.dart';
import 'package:web3dart/web3dart.dart';
import 'package:http/http.dart';

class BlockchainService {
  late Web3Client _client;
  late String _abiCode;
  late EthereumAddress _contractAddress;
  late DeployedContract _contract;
  late Credentials _credentials;

  BlockchainService() {
    _client = Web3Client("http://127.0.0.1:7545", Client()); // Ganache URL
  }

  Future<void> init() async {
    _abiCode = await rootBundle.loadString("assets/ReportStorage.json");
    final abi = jsonDecode(_abiCode);
    _contractAddress = EthereumAddress.fromHex("YOUR_DEPLOYED_CONTRACT_ADDRESS");

    _credentials = EthPrivateKey.fromHex("YOUR_TEST_PRIVATE_KEY");

    _contract = DeployedContract(
      ContractAbi.fromJson(jsonEncode(abi["abi"]), "ReportStorage"),
      _contractAddress,
    );
  }

  Future<String> sendReport(String ipfsHash) async {
    final function = _contract.function("storeReport");
    final txHash = await _client.sendTransaction(
      _credentials,
      Transaction.callContract(
        contract: _contract,
        function: function,
        parameters: [ipfsHash],
      ),
      chainId: 1337, // Ganache chain ID
    );
    return txHash;
  }

  Future<List> fetchReports() async {
    final function = _contract.function("getAllReports");
    return await _client.call(
      contract: _contract,
      function: function,
      params: [],
    );
  }
}
