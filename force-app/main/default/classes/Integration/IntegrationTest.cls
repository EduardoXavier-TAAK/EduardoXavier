@isTest
private class IntegrationTest {
  @TestSetup
  static void setupInboundOrderItems() {
    SObject accountGroup = Account_Group__c.SObjectType.newSObject();
    accountGroup.put('Name', 'Grupo inbound teste');
    insert accountGroup;

    SObject distributionCenter = Distribution_Center__c.SObjectType.newSObject();
    distributionCenter.put('Name', 'Centro inbound teste');
    distributionCenter.put('Code__c', 1);
    distributionCenter.put('ExternalId__c', '1');
    insert distributionCenter;

    Account account = new Account(
      Name = 'Conta inbound teste',
      CNPJ__c = '12345678901234',
      ExternalId__c = '1',
      Client_Group__c = (Id) accountGroup.get('Id'),
      Distribution_Center__c = (Id) distributionCenter.get('Id')
    );
    insert account;

    SObject hierarchy = Product_Hierarchy__c.SObjectType.newSObject();
    hierarchy.put('Name', 'Hierarquia inbound teste');
    hierarchy.put('Code__c', 1);

    insert hierarchy;

    List<Product2> products = new List<Product2>{
      new Product2(
        Name = 'Produto inbound 1',
        IsActive = true,
        ExternalId__c = '1',
        Product_Hierarchy__c = (Id) hierarchy.get('Id')
      ),
      new Product2(
        Name = 'Produto inbound 2',
        IsActive = true,
        ExternalId__c = '2',
        Product_Hierarchy__c = (Id) hierarchy.get('Id')
      ),
      new Product2(
        Name = 'Produto inbound 3',
        IsActive = true,
        ExternalId__c = '3',
        Product_Hierarchy__c = (Id) hierarchy.get('Id')
      )
    };
    insert products;

    Id standardPricebookId = Test.getStandardPricebookId();
    List<PricebookEntry> entries = new List<PricebookEntry>{
      new PricebookEntry(
        Pricebook2Id = standardPricebookId,
        Product2Id = products[0].Id,
        UnitPrice = 100,
        IsActive = true,
        ExternalId__c = '1'
      ),
      new PricebookEntry(
        Pricebook2Id = standardPricebookId,
        Product2Id = products[1].Id,
        UnitPrice = 100,
        IsActive = true,
        ExternalId__c = '2'
      ),
      new PricebookEntry(
        Pricebook2Id = standardPricebookId,
        Product2Id = products[2].Id,
        UnitPrice = 100,
        IsActive = true,
        ExternalId__c = '3'
      )
    };
    insert entries;

    Account_Address__c address = new Account_Address__c(
      Name = 'Endereco inbound teste',
      Account__c = account.Id,
      Public_Space__c = 'Rua teste',
      Postal_Code__c = '12345-678',
      District__c = 'Centro',
      ExternalId__c = '1'
    );
    insert address;

    SObject payment = Payment_Condition__c.SObjectType.newSObject();
    payment.put('Name', 'Condicao inbound teste');
    payment.put('ExternalId__c', '1');
    insert payment;

    Order orderRecord = new Order(
      AccountId = account.Id,
      Account_Address__c = address.Id,
      Customer__c = account.Id,
      Payment_Condition__c = (Id) payment.get('Id'),
      EffectiveDate = Date.today(),
      Status = 'Draft',
      Pricebook2Id = standardPricebookId,
      Shipping_Type__c = 'FOB',
      ExternalId__c = 'INBOUND-TEST'
    );
    insert orderRecord;

    insert new List<OrderItem>{
      new OrderItem(
        OrderId = orderRecord.Id,
        Product2Id = products[0].Id,
        PricebookEntryId = entries[0].Id,
        Quantity = 1,
        UnitPrice = 100,
        Shipping_Cost__c = 0,
        Tax_Percentage__c = 0,
        Margin_Percentage__c = 0,
        ExternalId__c = '1'
      ),
      new OrderItem(
        OrderId = orderRecord.Id,
        Product2Id = products[1].Id,
        PricebookEntryId = entries[1].Id,
        Quantity = 1,
        UnitPrice = 100,
        Shipping_Cost__c = 0,
        Tax_Percentage__c = 0,
        Margin_Percentage__c = 0,
        ExternalId__c = '2'
      ),
      new OrderItem(
        OrderId = orderRecord.Id,
        Product2Id = products[2].Id,
        PricebookEntryId = entries[2].Id,
        Quantity = 1,
        UnitPrice = 100,
        Shipping_Cost__c = 0,
        Tax_Percentage__c = 0,
        Margin_Percentage__c = 0,
        ExternalId__c = '3'
      )
    };
  }


  @isTest
  static void mockInboundSuccessAndError() {
    HttpRequest request = new HttpRequest();
    request.setEndpoint('https://example.com/inbound');
    request.setMethod('POST');

    String successBody = '{"status":"Sucesso","statusCode":200}';
    MockHttpResponseInbound inboundSuccess =
      new MockHttpResponseInbound(true, successBody, '');

    HTTPResponse successResponse = inboundSuccess.respond(request);

    System.assertEquals(200, successResponse.getStatusCode());
    System.assertEquals('OK', successResponse.getStatus());
    System.assertEquals(successBody, successResponse.getBody());
    System.assertEquals('application/json', successResponse.getHeader('Content-Type'));

    String errorBody = '{"status":"Erro","statusCode":500}';
    MockHttpResponseInbound inboundError =
      new MockHttpResponseInbound(false, '', errorBody);

    HTTPResponse errorResponse = inboundError.respond(new HttpRequest());
    System.assertEquals(500, errorResponse.getStatusCode());
    System.assertEquals('Internal Server Error', errorResponse.getStatus());
    System.assertEquals(errorBody, errorResponse.getBody());
  }

  @isTest
  static void outboundCalloutUsesHttpMock() {
    Order order = [SELECT Id, Status, EffectiveDate FROM Order WHERE ExternalId__c = 'INBOUND-TEST' LIMIT 1];

    Test.setMock(
      HttpCalloutMock.class,
      new MockHttpResponseOutbound(true, '{"status":"Sucesso","statusCode":200}', '')
    );

    Test.startTest();
    IntegrationOutbound.orderOutbound(order.Id);
    Test.stopTest();

    List<IntegrationLog__c> logs = [
      SELECT StatusCode__c, Status__c, PayloadOUT__c
      FROM IntegrationLog__c
      WHERE Order__c = :order.Id
      AND RecordType.DeveloperName = 'Outbound'
      ORDER BY CreatedDate DESC
      LIMIT 1
    ];

    System.assertEquals(1, logs.size());
    System.assertEquals(200, logs[0].StatusCode__c);
    System.assertEquals('Success', logs[0].Status__c);
    System.assert(logs[0].PayloadOUT__c.contains('INBOUND-TEST'));
  }
  
  /*@isTest
  static void outboundCalloutUsesHttpMock() {
    SObject accountGroup = (SObject) Account_Group__c.SObjectType.newSObject();
    accountGroup.put('Name', 'Grupo mock');
    insert accountGroup;
    
    Account account = new Account(
      Name = 'Conta mock',
    CNPJ__c = '12345678901234',
    ExternalId__c = 'ACCOUNT-MOCK',
    Client_Group__c = accountGroup.Id
      );
    insert account;
    
    Account_Address__c address = new Account_Address__c(
      Name = 'Endereco mock',
    Account__c = account.Id,
    Public_Space__c = 'Rua Mock',
    Postal_Code__c = '12345-678',
    District__c = 'Centro',
    ExternalId__c = 'ADDRESS-MOCK'
      );
    insert address;
    
    Id standardPricebookId = Test.getStandardPricebookId();
    SObject hierarchy = (SObject) Product_Hierarchy__c.SObjectType.newSObject();
    hierarchy.put('Name', 'Hierarquia mock');
    hierarchy.put('Code__c', 1);
    insert hierarchy;
    
    Product2 product = new Product2(
      Name = 'Produto mock',
    IsActive = true,
    ExternalId__c = 'PRODUCT-MOCK',
    Product_Hierarchy__c = hierarchy.Id
      );
    insert product;
    
    PricebookEntry entry = new PricebookEntry(
      Pricebook2Id = standardPricebookId,
    Product2Id = product.Id,
    UnitPrice = 25,
    IsActive = true,
    ExternalId__c = 'ENTRY-MOCK'
      );
    insert entry;
    
    SObject payment = (SObject) Payment_Condition__c.SObjectType.newSObject();
    payment.put('Name', 'Condicao mock');
    payment.put('ExternalId__c', 'PAYMENT-MOCK');
    insert payment;
    
    Order orderRecord = new Order(
    AccountId = account.Id,
    Account_Address__c = address.Id,
    Customer__c = account.Id,
    Payment_Condition__c = payment.Id,
    EffectiveDate = Date.today(),
    Status = 'Draft',
    Pricebook2Id = standardPricebookId,
    Shipping_Type__c = 'FOB',
    ExternalId__c = 'OUTBOUND-TEST'
      );
    insert orderRecord;
    
    OrderItem item = new OrderItem(
      OrderId = orderRecord.Id,
      PricebookEntryId = entry.Id,
      Quantity = 2,
      UnitPrice = 25
      );
    insert item;
    
    Test.setMock(HttpCalloutMock.class, new MockHttpResponseOutbound());
    
    Test.startTest();
    IntegrationOutbound.orderOutbound(orderRecord.Id);
    Test.stopTest();
    
    List<IntegrationLog__c> logs = [
      SELECT StatusCode__c, IntegrationStatus__c, PayloadOUT__c
      FROM IntegrationLog__c
      WHERE Order__c = :orderRecord.Id
      AND RecordType.DeveloperName = 'Outbound'
    ];
    
    System.assertEquals(200, logs[0].StatusCode__c);
    System.assertEquals('Success', logs[0].IntegrationStatus__c);
    System.assert(logs[0].PayloadOUT__c.contains('OUTBOUND-TEST'));
  }*/
}