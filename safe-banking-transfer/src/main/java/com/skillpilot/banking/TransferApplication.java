package com.skillpilot.banking;

import java.math.BigDecimal;
import java.util.Scanner;

public final class TransferApplication {
    private TransferApplication() {
    }

    public static void main(String[] args) {
        System.out.println("=== Safe Banking Transfer ===");
        try (Scanner scanner = new Scanner(System.in)) {
            long from = readLong(scanner, "From account ID: ");
            long to = readLong(scanner, "To account ID: ");
            System.out.print("Amount: ");
            BigDecimal amount = new BigDecimal(scanner.nextLine().trim());

            new TransferService().transfer(from, to, amount);
        } catch (NumberFormatException exception) {
            System.err.println("Invalid number. Enter account IDs and a valid decimal amount.");
            return;
        } catch (IllegalArgumentException exception) {
            System.err.println("Validation error: " + exception.getMessage());
        } catch (Exception exception) {
            System.err.println("Transfer failed: " + exception.getMessage());
            System.err.println("If the database operation started, the transaction was rolled back.");
        }
    }

    private static long readLong(Scanner scanner, String prompt) {
        System.out.print(prompt);
        return Long.parseLong(scanner.nextLine().trim());
    }
}
