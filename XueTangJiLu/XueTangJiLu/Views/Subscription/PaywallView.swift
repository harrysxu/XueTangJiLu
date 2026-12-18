//
//  PaywallView.swift
//  XueTangJiLu
//
//  Created by AI Assistant on 2026/2/26.
//

import SwiftUI
import StoreKit

/// 订阅页面 - Paywall
struct PaywallView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(StoreManager.self) private var storeManager
    @Environment(SubscriptionManager.self) private var subscriptionManager
    
    @State private var selectedProductID: Product.ID?
    // Always use the product (including the price) in the current StoreKit response.
    private var selectedProduct: Product? {
        storeManager.products.first { $0.id == selectedProductID }
    }

    @State private var showError = false
    @State private var showRestoreSuccess = false
    
    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: AppConstants.Spacing.xl) {
                    headerSection
                    featuresSection
                    
                    if storeManager.isLoading && storeManager.products.isEmpty {
                        ProgressView()
                            .padding(.vertical, AppConstants.Spacing.xl)
                    } else if storeManager.products.isEmpty {
                        loadFailedSection
                    } else {
                        productsSection
                        purchaseButton
                    }
                    
                    footerSection
                }
                .padding(.horizontal, AppConstants.Spacing.lg)
                .padding(.vertical, AppConstants.Spacing.xl)
            }
            .background(Color.pageBackground)
            .navigationTitle(String(localized: "subscription.title"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button {
                        dismiss()
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                            .foregroundStyle(.secondary)
                    }
                    .accessibilityIdentifier("paywall.close")
                }
            }
            .task {
                if storeManager.products.isEmpty {
                    await storeManager.loadProducts()
                }
                autoSelectRecommended()
            }
            .onChange(of: storeManager.products) { _, _ in
                autoSelectRecommended()
            }
            .alert(String(localized: "store.error.title"), isPresented: $showError) {
                Button(String(localized: "common.ok"), role: .cancel) {}
            } message: {
                if let error = storeManager.errorMessage {
                    Text(error)
                }
            }
            .alert(String(localized: "store.restore.success"), isPresented: $showRestoreSuccess) {
                Button(String(localized: "common.ok"), role: .cancel) {
                    dismiss()
                }
            } message: {
                Text(String(localized: "store.restore.success.message"))
            }
        }
    }
    
    private func autoSelectRecommended() {
        if selectedProduct == nil {
            selectedProductID = storeManager.products.first {
                IAPProduct(rawValue: $0.id)?.isRecommended == true
            }?.id ?? storeManager.products.first?.id
        }
    }
    
    // MARK: - Header Section
    
    private var headerSection: some View {
        VStack(spacing: AppConstants.Spacing.md) {
            Image(systemName: "crown.fill")
                .font(.system(size: 60))
                .foregroundStyle(
                    LinearGradient(
                        colors: [.brandPrimary, .brandPrimary.opacity(0.7)],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
                .shadow(color: .brandPrimary.opacity(0.3), radius: 10)
            
            Text(String(localized: "subscription.header.title"))
                .font(.title.bold())
            
            Text(String(localized: "subscription.header.subtitle"))
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
        }
        .padding(.top, AppConstants.Spacing.lg)
    }
    
    // MARK: - Features Section
    
    private var featuresSection: some View {
        VStack(alignment: .leading, spacing: AppConstants.Spacing.md) {
            ForEach(FeatureManager.premiumFeatures(), id: \.self) { feature in
                FeatureRow(feature: feature)
            }
        }
        .padding(AppConstants.Spacing.lg)
        .background(Color.cardBackground)
        .clipShape(RoundedRectangle(cornerRadius: AppConstants.CornerRadius.card))
    }
    
    // MARK: - Load Failed Section
    
    private var loadFailedSection: some View {
        VStack(spacing: AppConstants.Spacing.md) {
            Image(systemName: "wifi.exclamationmark")
                .font(.largeTitle)
                .foregroundStyle(.secondary)
            
            Text(String(localized: "store.error.load_failed"))
                .font(.subheadline)
                .foregroundStyle(.secondary)
            
            Button {
                Task { await storeManager.loadProducts() }
            } label: {
                HStack {
                    Image(systemName: "arrow.clockwise")
                    Text(String(localized: "store.button.retry"))
                }
                .font(.subheadline.weight(.medium))
                .padding(.horizontal, AppConstants.Spacing.lg)
                .padding(.vertical, AppConstants.Spacing.sm)
                .background(.brandPrimary)
                .foregroundStyle(.white)
                .clipShape(Capsule())
            }
        }
        .padding(.vertical, AppConstants.Spacing.xl)
    }
    
    // MARK: - Products Section
    
    private var productsSection: some View {
        VStack(spacing: AppConstants.Spacing.md) {
            ForEach(storeManager.products, id: \.id) { product in
                ProductCard(
                    product: product,
                    isSelected: selectedProduct?.id == product.id,
                    onTap: {
                        selectedProductID = product.id
                    }
                )
            }
        }
    }
    
    // MARK: - Purchase Button
    
    private var purchaseButton: some View {
        VStack(spacing: AppConstants.Spacing.sm) {
            if let selectedProduct, let plan = IAPProduct(rawValue: selectedProduct.id) {
                Text(verbatim: "\(selectedProduct.displayPrice) · \(plan.durationDescription)")
                    .font(.subheadline.weight(.semibold))
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier("paywall.selectedPrice")
            }
            Button {
                Task {
                    await purchaseSelectedProduct()
                }
            } label: {
                HStack {
                    if storeManager.isPurchasing {
                        ProgressView()
                            .tint(.white)
                    } else {
                        Text(selectedProduct?.type == .nonConsumable
                             ? String(localized: "subscription.button.buy_once")
                             : String(localized: "subscription.button.subscribe"))
                            .font(.headline)
                    }
                }
                .frame(maxWidth: .infinity)
                .frame(minHeight: AppConstants.Size.saveButtonHeight)
                .background(
                    LinearGradient(
                        colors: [.brandPrimary, .brandPrimary.opacity(0.7)],
                        startPoint: .leading,
                        endPoint: .trailing
                    )
                )
                .foregroundStyle(.white)
                .clipShape(RoundedRectangle(cornerRadius: AppConstants.CornerRadius.buttonLarge))
            }
            .disabled(selectedProduct == nil || storeManager.isPurchasing)
            .opacity(selectedProduct == nil ? 0.6 : 1.0)
            .accessibilityIdentifier("paywall.purchase")
            
            if let selectedProduct {
                Text(selectedProduct.type == .nonConsumable
                     ? String(localized: "subscription.button.one_time_info")
                     : String(localized: "subscription.button.price_info"))
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier("paywall.billingTerms")
            }
        }
    }
    
    // MARK: - Footer Section
    
    private var footerSection: some View {
        VStack(spacing: AppConstants.Spacing.md) {
            Button {
                Task {
                    await restorePurchases()
                }
            } label: {
                HStack {
                    if storeManager.isLoading {
                        ProgressView()
                            .controlSize(.small)
                    }
                    Text(String(localized: "subscription.button.restore"))
                        .font(.subheadline)
                }
            }
            .disabled(storeManager.isLoading)
            .accessibilityIdentifier("paywall.restore")
            
            HStack(spacing: AppConstants.Spacing.lg) {
                Link(String(localized: "subscription.link.privacy"), destination: URL(string: AppConstants.privacyPolicyURL)!)
                Text("•")
                Link(String(localized: "subscription.link.terms"), destination: URL(string: AppConstants.termsOfServiceURL)!)
            }
            .font(.caption)
            .foregroundStyle(.secondary)
        }
        .padding(.top, AppConstants.Spacing.md)
    }
    
    // MARK: - Actions
    
    private func purchaseSelectedProduct() async {
        guard let product = selectedProduct else { return }
        
        do {
            let purchased = try await storeManager.purchase(product)
            
            // 更新订阅状态
            subscriptionManager.updateSubscriptionStatus(from: storeManager)
            
            if purchased {
                dismiss()
            } else if storeManager.errorMessage != nil {
                showError = true
            }
            
        } catch {
            showError = true
        }
    }
    
    private func restorePurchases() async {
        await storeManager.restorePurchases()
        
        // 更新订阅状态
        subscriptionManager.updateSubscriptionStatus(from: storeManager)
        
        if subscriptionManager.isPremiumUser && storeManager.errorMessage == nil {
            showRestoreSuccess = true
        } else {
            showError = true
        }
    }
}

// MARK: - Feature Row

private struct FeatureRow: View {
    let feature: Feature
    
    var body: some View {
        HStack(spacing: AppConstants.Spacing.md) {
            Image(systemName: feature.icon)
                .font(.title3)
                .foregroundStyle(.brandPrimary)
                .frame(width: 28)
            
            VStack(alignment: .leading, spacing: 2) {
                Text(feature.localizedName)
                    .font(.subheadline.weight(.medium))
                
                Text(feature.detailedDescription)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            
            Spacer()
            
            Image(systemName: "checkmark.circle.fill")
                .foregroundStyle(.green)
        }
    }
}

// MARK: - Product Card

private struct ProductCard: View {
    let product: Product
    let isSelected: Bool
    let onTap: () -> Void
    
    private var iapProduct: IAPProduct? {
        IAPProduct(rawValue: product.id)
    }
    
    private var planDetails: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(iapProduct?.localizedTitle ?? product.displayName)
                .font(.headline)
            if let plan = iapProduct {
                Text(plan.durationDescription)
                    .font(.caption)
                    .foregroundStyle(isSelected ? .white : .secondary)
            }
        }
        .multilineTextAlignment(.leading)
    }

    private var price: some View {
        VStack(alignment: .trailing, spacing: 3) {
            Text(verbatim: product.displayPrice)
                .font(.title3.bold())
            if let plan = iapProduct, plan.monthCount > 1 {
                let monthly = product.price / Decimal(plan.monthCount)
                // Keep StoreKit's currency precision and round a half unit up, including JPY.
                let formatted = monthly.formatted(product.priceFormatStyle.rounded(rule: .toNearestOrAwayFromZero))
                Text(String(format: String(localized: "subscription.label.per_month"), formatted))
                    .font(.caption)
                    .foregroundStyle(isSelected ? .white : .brandPrimary)
            }
        }
        .multilineTextAlignment(.trailing)
    }

    private var symbol: some View {
        Image(systemName: iapProduct?.icon ?? "star")
            .font(.title2)
            .foregroundStyle(isSelected ? .white : .brandPrimary)
            .frame(width: 30)
            .accessibilityHidden(true)
    }

    var body: some View {
        Button(action: onTap) {
            VStack(alignment: .leading, spacing: 6) {
                if iapProduct?.isRecommended == true {
                    Text(String(localized: "subscription.label.recommended"))
                        .font(.caption.weight(.semibold))
                        .padding(.horizontal, 8)
                        .padding(.vertical, 2)
                        .background(.yellow)
                        .foregroundStyle(.black)
                        .clipShape(Capsule())
                }
                ViewThatFits(in: .horizontal) {
                    HStack {
                        symbol
                        planDetails.fixedSize()
                        Spacer(minLength: 8)
                        price.fixedSize()
                    }
                    VStack(alignment: .leading, spacing: 6) {
                        HStack {
                            symbol
                            planDetails
                        }
                        price.frame(maxWidth: .infinity, alignment: .trailing)
                    }
                    .fixedSize(horizontal: false, vertical: true)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(AppConstants.Spacing.lg)
            .background(
                isSelected ?
                LinearGradient(
                    colors: [.brandPrimary, .brandPrimary.opacity(0.7)],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                ) :
                LinearGradient(
                    colors: [Color.cardBackground, Color.cardBackground],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
            )
            .foregroundStyle(isSelected ? .white : .primary)
            .clipShape(RoundedRectangle(cornerRadius: AppConstants.CornerRadius.card))
            .overlay(
                RoundedRectangle(cornerRadius: AppConstants.CornerRadius.card)
                    .stroke(isSelected ? Color.clear : Color.brandPrimary.opacity(0.3), lineWidth: 1.5)
            )
            .shadow(
                color: isSelected ? .brandPrimary.opacity(0.4) : .clear,
                radius: 10,
                y: 4
            )
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("paywall.product.\(product.id)")
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}

#Preview {
    PaywallView()
        .environment(StoreManager())
        .environment(SubscriptionManager())
}
